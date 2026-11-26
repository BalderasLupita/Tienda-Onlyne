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

// ============================================================
// FIX DE PROGUARD PARA PLUGINS EN GRADLE 9 (flutter_inappwebview, etc.)
// ============================================================
subprojects {
    plugins.withId("com.android.library") {
        val android = extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)
        android?.buildTypes?.configureEach {
            val currentFiles = proguardFiles.toMutableList()
            proguardFiles.clear()
            
            currentFiles.forEach { file ->
                val fileName = if (file is java.io.File) file.name else file.toString()
                if (fileName.contains("proguard-android.txt")) {
                    proguardFiles(
                        com.android.build.gradle.ProguardFiles.getDefaultProguardFile(
                            "proguard-android-optimize.txt",
                            project.layout.buildDirectory
                        )
                    )
                } else {
                    proguardFiles(file)
                }
            }
        }
    }
}