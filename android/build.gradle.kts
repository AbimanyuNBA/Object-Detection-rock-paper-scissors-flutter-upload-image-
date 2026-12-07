allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(
                project.provider {
                    val javaTask = project.tasks.withType<JavaCompile>()
                        .findByName("compileDebugJavaWithJavac")
                        ?: project.tasks.withType<JavaCompile>().firstOrNull()
                    val target = javaTask?.targetCompatibility ?: "11"
                    org.jetbrains.kotlin.gradle.dsl.JvmTarget.fromTarget(
                        if (target == "1.8") "8" else target
                    )
                }
            )
        }
    }
}