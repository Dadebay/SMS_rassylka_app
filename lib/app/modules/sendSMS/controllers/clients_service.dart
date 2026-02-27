import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:stock_managament_app/app/modules/sendSMS/controllers/client_model.dart';
import 'package:stock_managament_app/app/product/constants/api_constants.dart';

class ClientsService {
  Future<List<ClientModel>> getClients() async {
    print('\n🔍 [CLIENTS] ===== Fetching Clients =====');
    final clientsUrl = ApiConstants.clientsUrl;
    print('🔍 [CLIENTS] URL: $clientsUrl');

    try {
      final response = await http.get(
        Uri.parse(clientsUrl),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      print('🔍 [CLIENTS] Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final decoded = json.decode(utf8.decode(response.bodyBytes));

        if (decoded is List) {
          print('✅ [CLIENTS] Success: Found ${decoded.length} clients');
          return decoded.map((item) => ClientModel.fromJson(item)).toList().reversed.toList();
        } else if (decoded is Map && decoded['results'] != null) {
          final list = decoded['results'] as List;
          print('✅ [CLIENTS] Success: Found ${list.length} clients (paginated)');
          return list.map((item) => ClientModel.fromJson(item)).toList().reversed.toList();
        } else {
          print('❌ [CLIENTS] Unexpected format: ${decoded.runtimeType}');
          return [];
        }
      } else {
        print('❌ [CLIENTS] Error: HTTP ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('❌ [CLIENTS] Exception: $e');
      return [];
    }
  }
}
