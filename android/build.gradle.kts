allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://phonepe.mycloudrepo.io/public/repositories/phonepe-intentsdk-android") }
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

// Older Flutter plugins pin compileSdk below the minimum required by their AndroidX dependencies.
subprojects {
    afterEvaluate {
        val androidLibrary =
            extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)
        if (androidLibrary != null && (androidLibrary.compileSdk ?: 0) < 37) {
            androidLibrary.compileSdk = 37
        }
    }
}

// Stripe's optional issuing push-provisioning SDK declares Google's private
// Tap and Pay artifact as a runtime dependency. AGP 9 release lint attempts to
// resolve it even when the app does not use push provisioning.
subprojects {
    if (name == "stripe_android") {
        configurations.configureEach {
            exclude(group = "com.google.android.gms", module = "play-services-tapandpay")
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
