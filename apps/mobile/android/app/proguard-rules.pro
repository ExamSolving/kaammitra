# Flutter adds this file to every release. The rules are Razorpay's own, from
# https://pub.dev/packages/razorpay_flutter
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-dontwarn proguard.annotation.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
