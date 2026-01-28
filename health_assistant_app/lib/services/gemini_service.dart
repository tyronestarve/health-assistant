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
# 📋 个人健康档案
## 👤 基本信息
- **用户**: 42岁 男性
- **核心诊断**: ⚠️ **严重代谢综合征**
- **当前干预**: 💉 **替尔泊肽 (Tirzepatide) 注射治疗中**

---

## 🔍 关键医学指标解读

### 1. 🩸 胰岛素 (Insulin) - 核心风险点
*   **当前值**: `66.10 uU/mL` (餐后2小时)
*   **正常参考**: `< 25-30 uU/mL`
*   **状态**: 🔴 **严重超标 (高胰岛素血症)**
*   **医学解读**: 
    您的胰岛素水平是正常值的2倍以上。这意味着由于**胰岛素抵抗**，您的细胞对胰岛素不敏感，导致胰腺被迫分泌巨量胰岛素来维持血糖。
*   **风险**: 
    - 🔒 **锁死脂肪**: 高水平胰岛素会抑制脂肪分解，使减重极其困难。
    - ⚡ **胰岛衰竭**: 长期超负荷工作可能导致胰腺功能永久受损。

### 2. 🍭 血糖 (Glucose)
*   **当前值**: `8.08 mmol/L` (餐后2小时)
*   **正常参考**: `< 7.8 mmol/L`
*   **状态**: 🟠 **糖尿病前期 (糖耐量受损)**
*   **风险**: 需警惕心血管损伤风险。

### 3. 🛡️ 肝脏与血脂
*   **GGT (谷氨酰转肽酶)**: `107 U/L` (正常 < 50) 🔴
    - 指示**肝细胞损伤**，通常由脂肪肝引起。
*   **脂肪肝**: 中度。
*   **血脂**: 总胆固醇 `7.02` (高), LDL `4.38` (高)。

---

## 💊 治疗方案与其机制

### 💉 替尔泊肽 (Tirzepatide)
*   **机制**: GLP-1 和 GIP 双受体激动剂。
*   **作用**:
    1.  **恢复敏感性**: 改善胰岛素敏感性。
    2.  **清空堆积**: 驱动内脏脂肪燃烧。
    3.  **保护胰岛**: 减轻胰腺负担。

### 📅 预期目标
3.  **体重** 持续下降至 75kg。

---

## 🚫 ⚠️ 酒精的特异性风险 (Critical Alcohol Warning)
**基于您当前的代谢状况与用药（Tirzepatide），饮酒具有“放大级”的危害：**

### 1. 代谢停滞 (Metabolic Pause)
*   **机制**: 肝脏将酒精视为代谢优先级的“毒素”进行清除。
*   **后果**: 此过程会强制**阻断脂肪氧化 (Fat Oxidation)**。每摄入30g酒精（约2杯），脂肪燃烧将完全停止**3-4小时**。这直接抵消了药物带来的燃脂红利。

### 2. 急性胰腺炎风险 (Pancreatitis Synergism)
*   **协同毒性**: GLP-1/GIP受体激动剂本身会轻微增加胰腺负荷。酒精是胰腺炎的强诱发因子。
*   **数据**: 两者叠加（Synergistic Effect）可将急性胰腺炎风险提升**5-10倍**。
*   **警告**: 严重时可导致不可逆的胰岛功能衰竭，直接导致胰岛素依赖型糖尿病。

### 3.低血糖休克 (Hypoglycemia)
*   **机制**: 酒精会抑制肝糖原异生 (Gluconeogenesis)。
*   **风险**: 在使用降糖药期间饮酒，当血糖自然下降时，肝脏**无法**启动应急机制输出葡萄糖，极易诱发无预兆的、致命性低血糖昏迷。

### 4. 肝损伤加速 (Liver Toxicity)
*   **现状**: 您当前的 `GGT: 107` (正常<50) 已指示显著的肝细胞压力。
*   **后果**: 此时饮酒相当于在“发炎的伤口”上撒盐，将显著加速从单纯性脂肪肝向**肝纤维化 (Fibrosis)** 的病理进程。
''';

  static String get userProfile => _userProfile;

  static final _client = http.Client();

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
Steps:
1. Think deeply about the food items, identifying ingredients and portion sizes. (You can think in any language, but final output must be JSON).
2. Consider the user's Metabolic Syndrome and Tirzepatide usage.
3. Output the FINAL result in a STRICT JSON block wrapped in ```json ... ```.

JSON Format:
{
  "conclusion": "Food Name (Chinese)",
  "calories": 123,
  "reasoning": "Nutritional Analysis (Chinese)",
  "suggestions": "Actionable Advice (Chinese)"
}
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
        "systemInstruction": {
           "parts": [{"text": "You are a professional nutritionist. Final JSON output MUST be in Chinese (Simplified)."}]
        },
        "generationConfig": {
          "temperature": 0.4,
          // Remove responseMimeType to allow Free-form Thinking + JSON Block
          // "responseMimeType": "application/json" 
        }
      };

      print('📸 Analyzing Image with Vertex AI Global (Gemini 3 Pro Image)...');

      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _apiKey
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 300)); // Explicit 5 mins timeout for Pro Vision

      print('📸 Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidate = data['candidates']?[0];
        
        // Accumulate text from ALL parts (Thinking + Response might be split)
        final parts = candidate?['content']?['parts'] as List?;
        final textBuffer = StringBuffer();
        if (parts != null) {
          for (final part in parts) {
            textBuffer.write(part['text'] ?? '');
          }
        }
        final text = textBuffer.toString();
        
        if (text.isNotEmpty) {
        if (text.isNotEmpty) {
          // Robust JSON Extraction: 
          // 1. Try to find the LAST ```json ... ``` block (Thinking models often output reasoning first, then final JSON)
          final matches = RegExp(r'```json\s*(\{.*?\})\s*```', multiLine: true, dotAll: true).allMatches(text);
          if (matches.isNotEmpty) {
             final jsonStr = matches.last.group(1);
             try {
                final decoded = jsonDecode(jsonStr!);
                if (decoded is Map) return Map<String, dynamic>.from(decoded);
             } catch (_) {}
          }

          // 2. Fallback: Find the LAST valid JSON object structure
          // Search from end to start for '}'
          int endIndex = text.lastIndexOf('}');
          while (endIndex != -1) {
            // Find opening '{' before this '}'
            int balance = 1;
            int startIndex = -1;
            for (int i = endIndex - 1; i >= 0; i--) {
              if (text[i] == '}') balance++;
              if (text[i] == '{') balance--;
              if (balance == 0) {
                startIndex = i;
                break;
              }
            }

            if (startIndex != -1) {
              var possibleJson = text.substring(startIndex, endIndex + 1);
              // Fix Trailing Commas: , } -> }
              possibleJson = possibleJson.replaceAll(RegExp(r',\s*}'), '}');
              // Fix Trailing Commas in Arrays: , ] -> ]
              possibleJson = possibleJson.replaceAll(RegExp(r',\s*\]'), ']');

              try {
                final decoded = jsonDecode(possibleJson);
                // Simple validation: must have 'conclusion' or 'calories'
                if (decoded is Map && (decoded.containsKey('conclusion') || decoded.containsKey('calories'))) {
                  return Map<String, dynamic>.from(decoded);
                }
              } catch (e) {
                print('⚠️ JSON Parse Failed for substring (Length: ${possibleJson.length}): $e');
                if (possibleJson.length < 500) print('Bad JSON: $possibleJson');
              }
            }
            
            // Move to next possible closing brace
            endIndex = text.lastIndexOf('}', endIndex - 1);
          }
          
          // 3. Last Result: If we are here, we failed to parse strict JSON.
          print('❌ All JSON Parsing Strategies Failed.');
          print('RAW OUTPUT START:\n${text.substring(0, text.length > 200 ? 200 : text.length)}...\nRAW OUTPUT END');
          
          return {
            "conclusion": "Meal Analysis (Raw)", 
            "calories": 0, 
            "reasoning": text, // Return full text for debug
            "suggestions": "Failed to parse JSON. Please try again."
          };
        }
        }
      }
      
      print('❌ Vision API Error: ${response.body}');
      return {
        "conclusion": "API Error: ${response.statusCode}", 
        "calories": 0, 
        "reasoning": "Server returned: ${response.body.substring(0, response.body.length > 100 ? 100 : response.body.length)}", 
        "suggestions": ""
      };

    } catch (e) {
      print('⚠️ Vision Network Error: $e');
      return {
        "conclusion": "Connection Failed", 
        "calories": 0, 
        "reasoning": "Error Detail: $e", 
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
      
      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': _apiKey
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 120)); // 2 mins for Text Pro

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
      
      final response = await _client.post(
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
