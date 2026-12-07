import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Model hasil satu deteksi objek pada gambar asli.
class Detection {
  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double score;
  final int classId;
  final String label;

  Detection({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.score,
    required this.classId,
    required this.label,
  });
}

/// Service deteksi objek on-device menggunakan YOLOv11 TFLite.
class DetectorService {
  static const String _modelPath = 'assets/model.tflite';
  static const String _labelsPath = 'assets/labels.txt';

  static const int inputSize = 640;
  static const double confThreshold = 0.35;
  static const double iouThreshold = 0.45;

  Interpreter? _interpreter;
  List<String> _labels = [];

  bool get isLoaded => _interpreter != null;

  /// Memuat model TFLite dan daftar label dari folder assets.
  Future<void> loadModel() async {
    _interpreter ??= await Interpreter.fromAsset(_modelPath);

    final rawLabels = await rootBundle.loadString(_labelsPath);
    _labels = rawLabels
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  /// Mendeteksi objek dari file gambar [imageFile].
  Future<List<Detection>> detect(File imageFile) async {
    if (_interpreter == null) {
      await loadModel();
    }

    final Uint8List bytes = await imageFile.readAsBytes();
    final img.Image? originalImage = img.decodeImage(bytes);
    if (originalImage == null) {
      throw Exception('Gagal membaca gambar');
    }

    final int origWidth = originalImage.width;
    final int origHeight = originalImage.height;

    // Resize gambar ke 640x640 sesuai input size YOLOv11
    final img.Image resizedImage = img.copyResize(
      originalImage,
      width: inputSize,
      height: inputSize,
    );

    // Susun input tensor [1, 640, 640, 3] dengan normalisasi 0.0 - 1.0
    final input = List.generate(
      1,
      (_) => List.generate(
        inputSize,
        (y) => List.generate(inputSize, (x) {
          final pixel = resizedImage.getPixel(x, y);
          return [
            pixel.r / 255.0,
            pixel.g / 255.0,
            pixel.b / 255.0,
          ];
        }),
      ),
    );

    // Cek shape output tensor model YOLOv11: umumnya [1, 4 + numClasses, 8400]
    final outputShape = _interpreter!.getOutputTensor(0).shape;
    final int dim1 = outputShape[1];
    final int dim2 = outputShape[2];

    final outputBuffer = List.generate(
      1,
      (_) => List.generate(dim1, (_) => List.filled(dim2, 0.0)),
    );

    _interpreter!.run(input, outputBuffer);

    final rawOutput = outputBuffer[0];
    final bool isChannelFirst = dim1 < dim2; // [7, 8400] vs [8400, 7]
    final int numPredictions = isChannelFirst ? dim2 : dim1;
    final int numChannels = isChannelFirst ? dim1 : dim2;
    final int numClasses = numChannels - 4;

    final List<Detection> candidates = [];

    for (int i = 0; i < numPredictions; i++) {
      double cx = isChannelFirst ? rawOutput[0][i] : rawOutput[i][0];
      double cy = isChannelFirst ? rawOutput[1][i] : rawOutput[i][1];
      double w = isChannelFirst ? rawOutput[2][i] : rawOutput[i][2];
      double h = isChannelFirst ? rawOutput[3][i] : rawOutput[i][3];

      // Cari kelas dengan skor tertinggi
      double maxScore = 0.0;
      int bestClassId = -1;

      for (int c = 0; c < numClasses; c++) {
        final double score =
            isChannelFirst ? rawOutput[4 + c][i] : rawOutput[i][4 + c];
        if (score > maxScore) {
          maxScore = score;
          bestClassId = c;
        }
      }

      if (maxScore < confThreshold || bestClassId < 0) continue;

      // Jika koordinat ter-normalisasi (0..1), skalakan ke inputSize (640)
      if (cx <= 1.0 && cy <= 1.0 && w <= 1.0 && h <= 1.0) {
        cx *= inputSize;
        cy *= inputSize;
        w *= inputSize;
        h *= inputSize;
      }

      // Konversi center (cx, cy, w, h) ke koordinat gambar asli (x1, y1, x2, y2)
      final double scaleX = origWidth / inputSize;
      final double scaleY = origHeight / inputSize;

      final double x1 = ((cx - w / 2) * scaleX).clamp(0.0, origWidth.toDouble());
      final double y1 =
          ((cy - h / 2) * scaleY).clamp(0.0, origHeight.toDouble());
      final double x2 = ((cx + w / 2) * scaleX).clamp(0.0, origWidth.toDouble());
      final double y2 =
          ((cy + h / 2) * scaleY).clamp(0.0, origHeight.toDouble());

      final String label = bestClassId < _labels.length
          ? _labels[bestClassId]
          : 'Class $bestClassId';

      candidates.add(
        Detection(
          x1: x1,
          y1: y1,
          x2: x2,
          y2: y2,
          score: maxScore,
          classId: bestClassId,
          label: label,
        ),
      );
    }

    return _nonMaxSuppression(candidates);
  }

  /// Menghapus bounding box yang saling tumpang tindih (NMS).
  List<Detection> _nonMaxSuppression(List<Detection> boxes) {
    boxes.sort((a, b) => b.score.compareTo(a.score));
    final List<Detection> selected = [];

    while (boxes.isNotEmpty) {
      final current = boxes.removeAt(0);
      selected.add(current);

      boxes.removeWhere((other) {
        if (current.classId != other.classId) return false;
        return _computeIoU(current, other) > iouThreshold;
      });
    }

    return selected;
  }

  double _computeIoU(Detection a, Detection b) {
    final double interLeft = max(a.x1, b.x1);
    final double interTop = max(a.y1, b.y1);
    final double interRight = min(a.x2, b.x2);
    final double interBottom = min(a.y2, b.y2);

    final double interWidth = max(0.0, interRight - interLeft);
    final double interHeight = max(0.0, interBottom - interTop);
    final double interArea = interWidth * interHeight;

    final double areaA = (a.x2 - a.x1) * (a.y2 - a.y1);
    final double areaB = (b.x2 - b.x1) * (b.y2 - b.y1);
    final double unionArea = areaA + areaB - interArea;

    return unionArea <= 0 ? 0.0 : interArea / unionArea;
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}