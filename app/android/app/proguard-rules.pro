# LiteRT-LM's native library calls back into its Kotlin classes by name
# (ADR-0180). Its AAR ships no keep rules of its own, so a shrunk release
# build would rename them and the first sentence would crash in JNI.
-keep class com.google.ai.edge.litertlm.** { *; }
-dontwarn com.google.ai.edge.litertlm.**
