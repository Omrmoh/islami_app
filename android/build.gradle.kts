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

// Force older plugin libraries (such as file_picker) to compile against SDK 36
subprojects {
    val bumpCompileSdk: (Project) -> Unit = { proj ->
        val androidExt = proj.extensions.findByName("android")
        if (androidExt is com.android.build.gradle.LibraryExtension) {
            if ((androidExt.compileSdk ?: 0) < 36) {
                androidExt.compileSdk = 36
            }
        }
    }
    if (project.state.executed) {
        bumpCompileSdk(project)
    } else {
        project.afterEvaluate { bumpCompileSdk(this) }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
