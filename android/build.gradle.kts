allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Plugins that still compile against an old Android API fail AGP 9's AAR
// metadata check, because the AndroidX libraries now in the build need API 34+.
// flutter_keyboard_visibility 6.0.0 (pinned by html_editor_enhanced and, via its
// fork, flutter_quill) uses 31. Raise any plugin below Flutter's compileSdk (36)
// to it. compileSdk only decides which APIs the code may call, so this does not
// change what the plugin does at runtime.
subprojects {
    val minCompileSdk = 36
    val raiseCompileSdk: Project.() -> Unit = {
        extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)?.let { android ->
            val current = android.compileSdkVersion
                ?.substringAfter("android-")
                ?.toIntOrNull()
            if (current != null && current < minCompileSdk) {
                android.compileSdkVersion(minCompileSdk)
            }
        }
    }
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
