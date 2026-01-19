"use client";

import { HealthRecord } from '@/lib/types';
import {
  LineChart,
  Line,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend,
  ResponsiveContainer,
  AreaChart,
  Area,
  ReferenceLine,
  Label
} from 'recharts';
import { Paper, Typography, Box } from '@mui/material';
import React from 'react';

interface WeightChartProps {
  data: HealthRecord[];
}

const CustomDot = (props: any) => {
  const { cx, cy, payload } = props;
  if (payload.injection) {
    return (
      <svg x={cx - 9} y={cy - 9} width={18} height={18} fill="#ef4444" viewBox="0 0 1024 1024">
        <path d="M512 0C229.2 0 0 229.2 0 512s229.2 512 512 512 512-229.2 512-512S794.8 0 512 0z" />
      </svg>
    );
  }
  return (
    <circle cx={cx} cy={cy} r={6} fill="#3b82f6" stroke="#ffffff" strokeWidth={2} />
  );
};

export default function WeightChart({ data }: WeightChartProps) {
  // Assuming height is constant or taking the latest
  const latestHeight = data.find(d => d.height > 0)?.height || 1.789;
  const idealWeight = 22 * (latestHeight * latestHeight); // BMI 22

  const weights = data.map(d => d.weight).filter(w => w > 0);
  const minWeight = Math.min(...weights);
  const maxWeight = Math.max(...weights);

  // Ensure the domain includes the ideal weight
  const yMin = Math.min(minWeight, idealWeight) - 1;
  const yMax = Math.max(maxWeight, idealWeight) + 1;

  const bmis = data.map(d => d.bmi).filter(b => b > 0);
  const minBMI = Math.min(...bmis);
  const maxBMI = Math.max(...bmis);
  const idealBMI = 24;

  const yMinBMI = Math.min(minBMI, idealBMI) - 0.5;
  const yMaxBMI = Math.max(maxBMI, idealBMI) + 0.5;

  return (
    <Paper
      elevation={0}
      sx={{
        p: 3,
        borderRadius: '24px',
        background: '#ffffff',
        border: '1px solid #e5e7eb',
        boxShadow: '0 10px 40px -10px rgba(0,0,0,0.08)'
      }}
    >
      <Box sx={{ display: 'flex', flexDirection: { xs: 'column', md: 'row' }, gap: 4 }}>
        {/* Weight Chart Section */}
        <Box sx={{ flex: 1, minWidth: 0 }}>
          <Typography variant="h6" sx={{ mb: 2, fontWeight: 700, color: '#1f2937' }}>
            Weight Trend (kg)
          </Typography>
          <Box sx={{ height: 350, width: '100%' }}>
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={data} margin={{ right: 20 }}>
                <defs>
                  <linearGradient id="colorWeight" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="#3b82f6" stopOpacity={0.2} />
                    <stop offset="95%" stopColor="#3b82f6" stopOpacity={0} />
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#e5e7eb" />
                <XAxis
                  dataKey="date"
                  axisLine={false}
                  tickLine={false}
                  tickFormatter={(value) => value.slice(5)}
                  tick={{ fill: '#374151', fontSize: 12, fontWeight: 500 }}
                  tickMargin={10}
                  interval={0}
                  angle={-45}
                  textAnchor="end"
                  height={60}
                />
                <YAxis
                  domain={[yMin, yMax]}
                  axisLine={false}
                  tickLine={false}
                  tickFormatter={(value) => value.toFixed(1)}
                  tick={{ fill: '#374151', fontSize: 13, fontWeight: 500 }}
                  label={{ value: 'Weight (kg)', angle: -90, position: 'insideLeft', fill: '#374151', fontWeight: 600 }}
                />
                <Tooltip
                  contentStyle={{
                    backgroundColor: 'rgba(255, 255, 255, 0.95)',
                    borderRadius: '12px',
                    border: 'none',
                    boxShadow: '0 4px 20px rgba(0,0,0,0.15)',
                    fontSize: '14px',
                    fontWeight: 500
                  }}
                />
                <Legend wrapperStyle={{ paddingTop: '10px' }} />

                <ReferenceLine
                  y={idealWeight}
                  stroke="#8b5cf6"
                  strokeDasharray="3 3"
                  strokeWidth={2}
                >
                  <Label value={`Target (${idealWeight.toFixed(1)}kg)`} position="insideBottomRight" fill="#8b5cf6" fontSize={13} fontWeight={600} offset={0} />
                </ReferenceLine>

                <Area
                  type="monotone"
                  dataKey="weight"
                  name="Weight"
                  stroke="#3b82f6"
                  strokeWidth={3}
                  fillOpacity={1}
                  fill="url(#colorWeight)"
                  dot={<CustomDot />}
                />
              </AreaChart>
            </ResponsiveContainer>
          </Box>
        </Box>

        {/* Divider for desktop could be nice, but gap is enough */}

        {/* BMI Chart Section */}
        <Box sx={{ flex: 1, minWidth: 0 }}>
          <Typography variant="h6" sx={{ mb: 2, fontWeight: 700, color: '#1f2937' }}>
            BMI Trend
          </Typography>
          <Box sx={{ height: 350, width: '100%' }}>
            <ResponsiveContainer width="100%" height="100%">
              <LineChart data={data} margin={{ right: 20 }}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#e5e7eb" />
                <XAxis
                  dataKey="date"
                  axisLine={false}
                  tickLine={false}
                  tickFormatter={(value) => value.slice(5)}
                  tick={{ fill: '#374151', fontSize: 12, fontWeight: 500 }}
                  tickMargin={10}
                  interval={0}
                  angle={-45}
                  textAnchor="end"
                  height={60}
                />
                <YAxis
                  domain={[yMinBMI, yMaxBMI]}
                  axisLine={false}
                  tickLine={false}
                  tickFormatter={(value) => value.toFixed(1)}
                  tick={{ fill: '#374151', fontSize: 13, fontWeight: 500 }}
                  label={{ value: 'BMI', angle: -90, position: 'insideLeft', fill: '#374151', fontWeight: 600 }}
                />
                <Tooltip
                  contentStyle={{
                    backgroundColor: 'rgba(255, 255, 255, 0.95)',
                    borderRadius: '12px',
                    border: 'none',
                    boxShadow: '0 4px 20px rgba(0,0,0,0.15)',
                    fontSize: '14px',
                    fontWeight: 500
                  }}
                />
                <Legend wrapperStyle={{ paddingTop: '10px' }} />

                <ReferenceLine
                  y={idealBMI}
                  stroke="#10b981"
                  strokeDasharray="3 3"
                  strokeWidth={2}
                >
                  <Label value={`Normal (${idealBMI})`} position="insideBottomRight" fill="#10b981" fontSize={13} fontWeight={600} offset={0} />
                </ReferenceLine>

                <Line
                  type="monotone"
                  dataKey="bmi"
                  name="BMI"
                  stroke="#10b981"
                  strokeWidth={3}
                  dot={{ r: 5, fill: '#10b981', strokeWidth: 2, stroke: '#fff' }}
                  activeDot={{ r: 7 }}
                />
              </LineChart>
            </ResponsiveContainer>
          </Box>
        </Box>
      </Box>
    </Paper>
  );
}
