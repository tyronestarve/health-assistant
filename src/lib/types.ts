export interface HealthRecord {
  date: string;
  height: number;
  weight: number;
  bmi: number;
  injection?: string; // e.g., "2.5mg"
  bodyType?: string;
  rowIndex: number;
  insight?: string;
}

export interface ChartDataPoints {
  date: string;
  weight: number;
  bmi: number;
  injection?: string;
}
