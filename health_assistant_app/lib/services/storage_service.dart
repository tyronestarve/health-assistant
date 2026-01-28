import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis_auth/auth_io.dart';
import 'package:googleapis/storage/v1.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';
import 'package:uuid/uuid.dart';
import 'package:crypto/crypto.dart'; // sha256
import 'package:basic_utils/basic_utils.dart'; // RSA Signing

class StorageService {
  static const _bucketName = 'health-assistant-uploads-mylearningproject-429903';
  AutoRefreshingAuthClient? _client;
  StorageApi? _storageApi;
  ServiceAccountCredentials? _credentials; // Store credentials for signing

  Future<void> init() async {
    if (_client != null) return;

    try {
      final credentialString = await rootBundle.loadString('assets/service_account.json');
      final jsonCreds = json.decode(credentialString);
      _credentials = ServiceAccountCredentials.fromJson(jsonCreds);
      
      _client = await clientViaServiceAccount(_credentials!, [StorageApi.devstorageReadWriteScope]);
      _storageApi = StorageApi(_client!);
      print('✅ StorageService Initialized');
    } catch (e) {
      print('❌ StorageService Init Error: $e');
      rethrow;
    }
  }

  Future<String?> uploadImage(Uint8List imageBytes, {String folder = 'meals'}) async {
    if (_storageApi == null) await init();

    try {
      final uuid = const Uuid().v4();
      final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final filename = '$folder/$dateStr/$uuid.jpg';
      
      final media = Media(
        Stream.value(imageBytes),
        imageBytes.length,
        contentType: 'image/jpeg',
      );

      await _storageApi!.objects.insert(
        Object(name: filename),
        _bucketName,
        uploadMedia: media,
        // predefinedAcl: 'publicRead', // REMOVED: Private by default
      );

      // Return the Canonical URL
      final url = 'https://storage.googleapis.com/$_bucketName/$filename';
      print('✅ Image Uploaded (Private): $url');
      return url;
    } catch (e) {
      print('❌ Image Upload Error: $e');
      return null;
    }
  }

  Future<String> getSignedUrl(String pathOrUrl) async {
    if (_credentials == null) await init();
    
    // 1. Extract Path
    String objectName = pathOrUrl;
    final prefix = 'https://storage.googleapis.com/$_bucketName/';
    if (objectName.startsWith(prefix)) {
      objectName = objectName.replaceFirst(prefix, '');
    }

    // 2. V4 Signing Parameters
    final now = DateTime.now().toUtc();
    final expiration = now.add(const Duration(hours: 1));
    final timestamp = DateFormat("yyyyMMdd'T'HHmmss'Z'").format(now);
    final dateKey = DateFormat("yyyyMMdd").format(now);
    
    final credential = '${_credentials!.email}/$dateKey/auto/storage/goog4_request';
    final canonicalHeaders = 'host:storage.googleapis.com\n'; // Reverted: Must end with \n
    final signedHeaders = 'host';
    
    final queryParams = {
      'X-Goog-Algorithm': 'GOOG4-RSA-SHA256',
      'X-Goog-Credential': credential,
      'X-Goog-Date': timestamp,
      'X-Goog-Expires': '3600',
      'X-Goog-SignedHeaders': signedHeaders,
    };

    // Sort Query Params
    final sortedKeys = queryParams.keys.toList()..sort();
    final canonicalQueryString = sortedKeys.map((k) => '$k=${Uri.encodeComponent(queryParams[k]!)}').join('&');

    // 3. Canonical Request
    final canonicalRequest = [
      'GET',
      // Path must be absolute, starting with /
      '/${Uri.encodeComponent(_bucketName)}/${objectName.split('/').map(Uri.encodeComponent).join('/')}',
      canonicalQueryString,
      canonicalHeaders,
      signedHeaders,
      'UNSIGNED-PAYLOAD'
    ].join('\n');

    // 4. String to Sign
    final stringToSign = [
      'GOOG4-RSA-SHA256',
      timestamp,
      '$dateKey/auto/storage/goog4_request',
      sha256.convert(utf8.encode(canonicalRequest)).toString() // Hex
    ].join('\n');
    
    // 5. Signature Calculation (Using CryptoUtils from basic_utils)
    // We need to parse the PEM private key
    final privateKey = CryptoUtils.rsaPrivateKeyFromPem(_credentials!.privateKey);
    final signature = CryptoUtils.rsaSign(privateKey, Uint8List.fromList(utf8.encode(stringToSign)));
    // Wait, rsaSign usually returns bytes. We need Hex.
    // CryptoUtils.rsaSign returns Uint8List.
    final signatureHex = signature.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    final finalUrl = 'https://storage.googleapis.com/$_bucketName/$objectName?$canonicalQueryString&X-Goog-Signature=$signatureHex';
    // print('📝 V4 Signing Debug:');
    // print('CanonReq:\n$canonicalRequest');
    // print('StringToSign:\n$stringToSign');
    print('🔑 Generated Signed URL: $finalUrl');
    
    return finalUrl;
  }
}
