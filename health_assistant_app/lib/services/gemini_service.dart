import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  late final String _apiKey;
  // Validated Global Endpoint
  static const _baseUrl = 'https://aiplatform.googleapis.com/v1beta1/projects/mylearningproject-429903/locations/global/publishers/google/models';

  static const _userProfile = '''
# 📋 个人健康档案 (Personal Health Profile)

## 👤 基本信息
- **用户**: 42岁 男性
- **核心诊断**: ⚠️ **严重代谢综合征 (Metabolic Syndrome)**
- **当前干预**: 💉 **替尔泊肽 (Tirzepatide) 注射治疗中**

---

## 🔍 关键医学指标解读 (Critical Markers)

### 1. 🩸 胰岛素 (Insulin) - 核心风险点
*   **当前值**: `66.10 uU/mL` (餐后2小时)
*   **正常参考**: `< 25-30 uU/mL`
*   **状态**: 🔴 **严重超标 (高胰岛素血症)**
*   **医学解读**: 
    您的胰岛素水平是正常值的2倍以上。这意味着由于**胰岛素抵抗 (Insulin Resistance)**，您的细胞对胰岛素不敏感，导致胰腺被迫分泌巨量胰岛素来维持血糖。
*   **风险**: 
    - 🔒 **锁死脂肪**: 高水平胰岛素会抑制脂肪分解，使减重极其困难。
    - ⚡ **胰岛衰竭**: 长期超负荷工作可能导致胰腺功能永久受损（从抵抗转为缺乏）。

### 2. 🍭 血糖 (Glucose)
*   **当前值**: `8.08 mmol/L` (餐后2小时)
*   **正常参考**: `< 7.8 mmol/L`
*   **状态**: 🟠 **糖尿病前期 (IGT - 糖耐量受损)**
*   **风险**: 即使有巨量胰岛素帮助，血糖依然未能完全回落到正常值，说明代谢失衡已触及防线边缘。需警惕心血管损伤风险。

### 3. 🛡️ 肝脏与血脂
*   **GGT (谷氨酰转肽酶)**: `107 U/L` (正常 < 50) 🔴
    - 指示**肝细胞损伤**，通常由脂肪肝引起。
*   **脂肪肝**: 中度。内脏脂肪堆积是导致胰岛素抵抗的根源之一。
*   **血脂**: 总胆固醇 `7.02` (高), LDL `4.38` (高)。血管硬化风险增加。

---

## 💊 治疗方案与其机制

### 💉 替尔泊肽 (Tirzepatide)
*   **机制**: 它是 **GLP-1** 和 **GIP** 双受体激动剂。
*   **如何解决您的问题**:
    1.  **恢复敏感性**: 直接改善胰岛素敏感性，让胰岛素水平回落。
    2.  **清空堆积**: 强效驱动内脏脂肪（肝脏脂肪）燃烧，从根源解除“抵抗”。
    3.  **保护胰岛**: 减轻胰腺负担，修复受损的血糖调节机制。

### 📅 预期目标
1.  **空腹/餐后胰岛素** 回落至 30以下。
2.  **GGT** 降至 50以内（肝脏炎症消退）。
3.  **体重** 持续下降至目标区间 (75kg)。
''';

  static String get userProfile => _userProfile;

  GeminiService() {
    _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    if (_apiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY not found');
    }
  }

  // NOTE: For Vision, we still use SDK for convenience if possible, or fallback.
  // But since we know SDK fails on Auth, let's use direct HTTP for Vision too?
  // User mainly complained about Weight Analysis. Let's fix Weight first.
  // For now leaving Vision using SDK (might fail).
  // Migrated to Vertex AI HTTP (Gemini 3 Pro Image) to resolve Auth issues and align with Weight Analysis.
  // Model: gemini-3-pro-image-preview (Global)
  Future<Map<String, dynamic>> analyzeImage(Uint8List imageBytes) async {
    try {
      final base64Image = base64Encode(imageBytes);
      final url = Uri.parse('$_baseUrl/gemini-3-pro-image-preview:generateContent');
      
      final prompt = '''
Analyze this meal image.
User Profile:
$_userProfile

Task:
1. Identify the food item(s).
2. Estimate total calories.
3. Provide a short reasoning/nutritional critique based on the user's Metabolic Syndrome (severe insulin resistance) and Tirzepatide usage.
4. Suggest a quick improvement or alternative if unhealthy.

Return strictly raw JSON (no markdown code blocks).
Keys: "conclusion" (Food Name), "calories" (int), "reasoning" (Short Text), "suggestions" (Text).
''';

      final body = {
        "contents": [
          {
            "role": "user",
            "parts": [
              {"text": prompt},
              {
                "inlineData": {
                  "mimeType": "image/jpeg",
                  "data": base64Image
                }
              }
            ]
          }
        ],
        "generationConfig": {
          "temperature": 0.4,
          "responseMimeType": "application/json"
        }
      };

      print('📸 Analyzing Image with Vertex AI Global (Gemini 3 Pro Image)...');

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _apiKey
        },
        body: jsonEncode(body),
      );

      print('📸 Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidate = data['candidates']?[0];
        final text = candidate?['content']?['parts']?[0]?['text'];
        
        if (text != null && text.isNotEmpty) {
          // Clean potential markdown wrappers just in case
          final cleanText = text.replaceAll('```json', '').replaceAll('```', '').trim();
          return jsonDecode(cleanText);
        }
      }
      
      print('❌ Vision API Error: ${response.body}');
      return {
        "conclusion": "Analysis Failed", 
        "calories": 0, 
        "reasoning": "Service Error (${response.statusCode})", 
        "suggestions": ""
      };

    } catch (e) {
      print('⚠️ Vision Network Error: $e');
      return {
        "conclusion": "Network Error", 
        "calories": 0, 
        "reasoning": "Could not connect to AI service.", 
        "suggestions": ""
      };
    }
  }

  /// Analyze weight trend using Vertex AI Global Endpoint (HTTP)
  Future<String> analyzeWeightTrend(double currentWeight, List<String> historyLines) async {
    try {
      final historyText = historyLines.join('\n');
      final prompt = '''
$_userProfile

历史体重记录 (最近7条 - Context):
$historyText
今日体重 (New Entry): $currentWeight kg

Task:
Analyze the new entry based on the context.
Return a single string with "Status: Analysis" format.

Strict Rules (from Web Protocol):
- **正常减重 (Normal Loss)**: -0.1kg to -0.5kg / day.
- **快速减重 (Rapid Loss)**: > -1.0kg / day.
- **数值波动 (Fluctuation)**: Small increase (< 0.5kg).
- **反弹警示 (Rebound)**: Large increase (> 0.5kg).
- **平台期 (Plateau)**: -0.1kg to +0.1kg.

Output Style:
Language: Chinese (Simplified).
Format: "Title: Detail". 
Example: "正常减重: 单日下降 0.4kg。处于理想区间，代谢表现稳定。"

请结合用户【替尔泊肽】用药背景（该药通常会导致快速减重）进行点评。
''';

      final url = Uri.parse('$_baseUrl/gemini-3-pro-preview:generateContent');
      
      final body = {
        "contents": [
          {
            "role": "user",
            "parts": [{"text": prompt}]
          }
        ],
        "systemInstruction": {
           "parts": [{"text": "你是专业的数据驱动型代谢健康决策专家。基于用户42岁男性、严重代谢综合征、替尔泊肽用药背景进行分析。"}]
        },
        "generationConfig": {
          "temperature": 0.7,
          "maxOutputTokens": 8192, // Increased for Thinking Model (Pro eats tokens for thoughts)
        }
      };

      print('🚀 Requesting Vertex AI Global: $url');
      
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _apiKey
        },
        body: jsonEncode(body),
      );

      print('📩 Status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidate = data['candidates']?[0];
        final text = candidate?['content']?['parts']?[0]?['text'];
        
        if (text != null && text.isNotEmpty) {
          return text.trim();
        } else {
          print('⚠️ AI Response Empty. Body: ${response.body}');
          if (candidate?['finishReason'] == 'SAFETY') {
            return "AI拒绝回答 (安全策略)";
          }
          return "无分析内容 (Raw: ${candidate?['finishReason']})";
        }
      } else {
        print('❌ API Error: ${response.body}');
        return "AI服务异常 (${response.statusCode})";
      }

    } catch (e) {
      print('❌ Network Error: $e');
      return "网络请求失败";
    }
  }
  Future<String> chat(String message, List<Map<String, String>> history, {String? recordContext}) async {
    try {
      final url = Uri.parse('$_baseUrl/gemini-3-flash-preview:generateContent'); // Use Fast Model for Chat
      
      final contents = <Map<String, dynamic>>[];
      
      // Add History
      for (final msg in history) {
        contents.add({
          "role": msg['role'] == 'user' ? 'user' : 'model',
          "parts": [{"text": msg['text']}]
        });
      }
      
      // Add Current Message
      contents.add({
        "role": "user",
        "parts": [{"text": message}]
      });

      String systemText = "你是专为该用户服务的代谢矫正专家 (Health Coach AI)。\n\n用户档案:\n$_userProfile";
      if (recordContext != null && recordContext.isNotEmpty) {
        systemText += "\n\n最新健康记录 (Context):\n$recordContext";
      }
      systemText += "\n\n请以富有同理心、专业且鼓励的口吻回答用户的健康咨询。回答要简练，重点突出。";

      final body = {
        "contents": contents,
        "systemInstruction": {
           "parts": [{"text": systemText}]
        },
        "generationConfig": {
          "temperature": 0.7,
        }
      };

      print('💬 Chatting with Vertex AI...');
      
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _apiKey
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
        return text ?? "AI无回复";
      } else {
        return "服务异常: ${response.statusCode}";
      }

    } catch (e) {
      return "网络错误: $e";
    }
  }
}
