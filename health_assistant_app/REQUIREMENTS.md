# Health Assistant App - Detailed Requirements Specification

## 1. Overview
The **Health Assistant App** is a personal tracking application designed to help users manage weight loss (specifically using GLP-1 medications like Tirzepatide/Semaglutide) and monitor diet through AI.
It leverages **Google Sheets** as a cloud database and **Google Gemini** for intelligent data analysis (Food Calories & Weight Trends).

## 2. Technology Stack
*   **Frontend**: Flutter (Dart) - Optimized for **iOS** (primary) and macOS (dev).
*   **Cloud Database**: Google Sheets API (via user's Google Account service account).
*   **Local Cache**: `sqflite` (SQLite) for offline access and performance.
*   **AI**:
    *   **Vision**: Gemini Pro Vision (Food Analysis).
    *   **Reasoning**: Gemini Pro (Weight Trend Analysis).
*   **Authentication**: Service Account JSON (embedded/secure storage) or ADC.

## 3. Core Features & Requirements

### 3.1. Home Dashboard (`HomeScreen`)
*   **Summary Card**:
    *   **Total Loss**: Calculate diff between *Initial Weight* (first record with weight > 0) and *Current Weight*.
    *   **Duration**: Days since start.
    *   **Averages**: Daily (Loss/Days), Weekly (Loss/Weeks), Monthly (Loss/Months).
    *   **Prediction**: "Days Remaining" calculated based on Daily Avg Loss vs Target (75kg).
    *   **Current Injection**: Show latest logged Dose (e.g., "5mg").
*   **Record List**:
    *   **Sorting**: Date Descending (Newest top).
    *   **Grouping**: Support Daily, Weekly, Monthly views (Aggregate averages for W/M).
    *   **Items**:
        *   **Weight**: Show Date, Weight, BMI, Status Icon (Normal/Rapid/Plateau - mapped from AI analysis if available), Daily Change (vs previous record).
        *   **Meal**: Show Time, extracted Food Name. Expansion shows Calories + AI Reasoning + Photo.
        *   **Injection**: Marked with 💉 icon.

### 3.2. Weight Logging & AI Analysis
*   **Input**: Date picker, Weight (double, kg).
*   **Logic**:
    1.  Save to Local DB & Google Sheets immediately.
    2.  **AI Trigger**:
        *   Fetch **History Context**: Must retrieve the **most recent 7 weight records**.
        *   **CRITICAL**: Records must be sorted **Date DESC** (Newest first) before taking top 7, ensuring AI compares against yesterday/this week, not the start of the journey.
    3.  **Prompt**: Ask Gemini to analyze the trend (Drop, Plateau, Rebound) and potential causes based on context.
    4.  **Storage**: Save AI response text to `analysis` column in Sheets.

### 3.3. Meal Logging (AI Vision)
*   **Input Options**:
    *   📷 **Camera**: Take a fresh photo.
    *   🖼️ **Gallery**: Select from Photo Library (Requires `NSPhotoLibraryUsageDescription`).
*   **Process**:
    1.  Compress image (max width 1024).
    2.  Send to Gemini Vision.
    3.  **Prompt**: "Identify food, estimate calories, healthiness level, and provide a short summary."
*   **Confirmation**: Show analyzed results (Food Name, Calories) in a Dialog before saving.

### 3.4. Injection Tracking
*   **Input**: Date, Dosage (Dropdown: 2.5mg, 5mg, 7.5mg, 10mg, 12.5mg, 15mg).
*   **Logic**: Serves as a marker for the "Summary Card" to show current medication phase.

### 3.5. Statistics & Charts (`StatsScreen`)
*   **Charts**:
    1.  **Weight Trend**: Line Chart.
    2.  **BMI Trend**: Line Chart.
*   **Visual Requirements**:
    *   **Reference Lines**: 
        *   Weight Target: **75.0 kg** (Green dashed line).
        *   BMI Normal: **24.0** (Green dashed line).
    *   **Data Labels**:
        *   **Touch Interaction**: On touch/drag, show a **Blue Tooltip** with Date and Value (1 decimal place).
        *   **Permanent Labels**: Always show labels for **Min**, **Max**, and **Last** points. If total points < 15, show **All** labels.
        *   **Formatting**: Values must use `toStringAsFixed(1)` (e.g., "84.2", not "84.2333").
    *   **Layout**: Labels must NOT be clipped by screen edges (`fitInsideHorizontally: true`).

## 4. Data Model (Google Sheets Schema)
The Sheet acts as the master DB. Columns:
1.  **Date** (YYYY-MM-DD or ISO)
2.  **Type** ('weight', 'meal', 'injection')
3.  **Weight** (kg, number)
4.  **Height** (cm) - used for BMI calc.
5.  **BMI** (Formula or stored)
6.  **Calories** (number)
7.  **Title** (Food Name)
8.  **Image URL** (Drive ID or Storage Link - currently unused/local-only or base64 logic pending)
9.  **Has Injection** (0/1)
10. **Injection Dose** (String)
11. **Note** (User manual notes)
12. **Analysis** (AI Generated Text)

## 5. Deployment / CI
*   **Platform**: iOS.
*   **Build Command**: `flutter run --release`.
*   **Signing**: Managed automatically (Personal Team).

---
*End of Requirements*
