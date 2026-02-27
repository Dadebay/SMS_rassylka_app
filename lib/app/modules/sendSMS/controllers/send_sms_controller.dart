import 'package:get/get.dart';

class SendSMSController extends GetxController {
  RxList clients = [].obs;
  RxBool loadData = false.obs;
  getAllClients() async {
    loadData.value = true;
    clients.clear();

    loadData.value = false;
  }
}
