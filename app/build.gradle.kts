plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.google.services) apply false
}

// Instant messages need the file google-services.json from Firebase. Without it the app builds and works, and looks for news by itself.
if (file("google-services.json").exists()) apply(plugin = "com.google.gms.google-services")

android {
    namespace = "com.yules.app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.yules.app"
        minSdk = 24
        targetSdk = 36
        versionCode = 8
        versionName = "3.0"
    }
    // The same page as on the iPhone.
    sourceSets["main"].assets.srcDir("../web")

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures { buildConfig = true }
    testOptions.unitTests.isIncludeAndroidResources = true
}

// The simulated phone is one big file. Gradle fetches it like everything else, because Robolectric's own way often fails in the automatic checks.
val simulatedPhone: Configuration by configurations.creating
val copySimulatedPhone by tasks.registering(Copy::class) { from(simulatedPhone); into(layout.buildDirectory.dir("simulated-phone")) }
tasks.withType<Test>().configureEach {
    dependsOn(copySimulatedPhone)
    systemProperty("robolectric.offline", "true")
    systemProperty("robolectric.dependency.dir", layout.buildDirectory.dir("simulated-phone").get().asFile.path)
}

dependencies {
    simulatedPhone("org.robolectric:android-all-instrumented:15-robolectric-12650502-i7")
    implementation(libs.firebase.messaging)
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303") // Android's own is only a shell in tests
    testImplementation("org.robolectric:robolectric:4.14.1") // a simulated phone, for the notification and the widget
}
