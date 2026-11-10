# R8 keep rules for ML Kit text recognition.
# Only the Latin recognizer module is included as a dependency; the
# plugin references option classes for other languages that do not exist
# in the compiled output. Suppress those references so release minification
# can complete. See build/app/outputs/mapping/release/missing_rules.txt.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
