import 'package:get/get.dart';
import 'package:stock_managament_app/app/modules/sendSMS/controllers/client_model.dart';

class ClientsController extends GetxController {
  // API'den gelen müşteriler (artık kullanılmıyor - Excel'e geçildi)
  RxList<ClientModel> clients = <ClientModel>[].obs;
  RxList<ClientModel> searchResult = <ClientModel>[].obs;
  RxInt currentPage = 1.obs;

  // Excel'den import edilen numaralar
  RxList<String> importedNumbers = <String>[].obs;

  /// Arama yapma (hem API hem de Excel numaraları için)
  void onSearchTextChanged(String word) {
    searchResult.clear();
    if (word.isEmpty) {
      update();
      return;
    }
    List<String> words = word.trim().toLowerCase().split(' ');
    searchResult.value = clients.where((client) {
      final name = client.name.toLowerCase();
      final phone = client.phone.toLowerCase();
      final address = client.address.toLowerCase();
      return words.every((word) => name.contains(word.toLowerCase()) || phone.contains(word.toLowerCase()) || address.contains(word.toLowerCase()));
    }).toList();
  }

  /// Excel'den import edilen tüm numaraları ekle (duplicate'leri filtrele)
  void addImportedNumbers(List<String> numbers) {
    final cleaned = numbers.map((n) => n.trim()).where((n) => n.isNotEmpty).toList();
    for (final n in cleaned) {
      if (!importedNumbers.contains(n)) {
        importedNumbers.add(n);
      }
    }
  }

  /// Belirli bir numarayı sil
  void deleteImportedNumber(String number) {
    importedNumbers.remove(number);
    // Aynı zamanda seçiliyse kaldır
    clients.removeWhere((c) => c.phone == number);
  }

  /// Seçili numaraları sil
  void deleteSelectedNumbers(Set<String> selectedNumbers) {
    importedNumbers.removeWhere((n) => selectedNumbers.contains(n));
  }

  /// Tüm import edilmiş numaraları temizle
  void clearAllImportedNumbers() {
    importedNumbers.clear();
  }

  /// ImportedNumbers listesini ClientModel listesine çevir (SMS gönderme için)
  List<ClientModel> importedNumbersAsClients() {
    return importedNumbers
        .map((phone) => ClientModel(
              name: '',
              address: '',
              phone: phone,
            ))
        .toList();
  }
}
