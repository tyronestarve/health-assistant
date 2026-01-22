export interface HealthRecord {
  date: string;
  height: number;
  weight: number;
  bmi: number;
  injection?: string; // e.g., "2.5mg"
  bodyType?: string;
  rowIndex: number;
  insight?: string;
  hasMeal?: boolean;
}

export interface ChartDataPoints {
  date: string;
  weight: number;
  bmi: number;
  injection?: string;
  hasMeal?: boolean; // marker for UI
}

export interface MealRecord {
  date: string;
  type: 'Breakfast' | 'Lunch' | 'Dinner' | 'Snack';
  time: string;
  conclusion: string;
  reasoning: string;
  imageUrl: string;
  timestamp: string;
}
