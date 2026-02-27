import 'package:get/get.dart';
import '../controllers/clients_controller.dart';
import '../controllers/send_sms_controller.dart';

class SendSMSBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ClientsController>(() => ClientsController());
    Get.lazyPut<SendSMSController>(() => SendSMSController());
  }
}
