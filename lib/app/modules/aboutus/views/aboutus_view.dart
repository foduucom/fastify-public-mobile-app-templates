import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:get/get.dart';
import '../controllers/aboutus_controller.dart';

class AboutusView extends GetView<AboutusController> {
  const AboutusView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Us')),
      body: Obx(() {
        if (controller.isLoading.value &&
            controller.aboutUsDetials.value.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.hasError.value &&
            controller.aboutUsDetials.value.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('About Us content is unavailable.'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: controller.aboutUsContetn,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: controller.aboutUsContetn,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [Html(data: controller.aboutUsDetials.value)],
          ),
        );
      }),
    );
  }
}
