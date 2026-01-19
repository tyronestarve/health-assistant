"use client";

import { useEffect, useState } from 'react';
import { HealthRecord } from '@/lib/types';
import WeightChart from './WeightChart';
import AIChat from './AIChat';
import { Box, Typography, CircularProgress, Container, Button, Paper } from '@mui/material';
import AutoAwesomeIcon from '@mui/icons-material/AutoAwesome';

export default function Dashboard() {
  const [data, setData] = useState<HealthRecord[] | null>(null);
  const [loading, setLoading] = useState(true);
  const [analyzing, setAnalyzing] = useState(false);
  // Unused analysis state removed or kept if needed for something else? 
  // It was unused in the view. kept just in case.
  const [analysis, setAnalysis] = useState<string | null>(null);

  useEffect(() => {
    fetch('/api/data')
      .then((res) => res.json())
      .then((res) => {
        if (res.records) setData(res.records);
      })
      .catch((err) => console.error(err))
      .finally(() => setLoading(false));
  }, []);

  // Auto-analyze if needed logic kept
  useEffect(() => {
    if (data && !analysis && !analyzing) {
      handleAnalyze();
    }
  }, [data]);

  const handleAnalyze = async () => {
    if (!data) return;
    setAnalyzing(true);
    try {
      const res = await fetch('/api/analyze', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ records: data }),
      });
      const json = await res.json();

      if (json.updated) {
        const newDataRes = await fetch('/api/data');
        const newDataJson = await newDataRes.json();
        if (newDataJson.records) setData(newDataJson.records);
      }
    } catch (err) {
      console.error(err);
    } finally {
      setAnalyzing(false);
    }
  };

  if (loading) {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', alignItems: 'center', height: '100vh' }}>
        <CircularProgress />
      </Box>
    );
  }

  return (
    <Box sx={{
      minHeight: '100vh',
      background: '#f8fafc',
      py: 4,
      px: { xs: 2, md: 4 }
    }}>
      <Container maxWidth="xl" sx={{ py: 4 }}>
        <Typography variant="h4" fontWeight={800} sx={{ mb: 4, letterSpacing: '-0.02em', color: '#1f2937' }}>
          Health Assistant
        </Typography>

        <div className="flex flex-col gap-8">
          <div className="w-full">
            {data && <WeightChart data={data} />}
          </div>

          <Box sx={{ mb: 4 }}>
            <Box sx={{ minWidth: 0 }}>
              <Paper sx={{
                p: 3,
                borderRadius: '24px',
                boxShadow: '0 10px 40px -10px rgba(0,0,0,0.08)',
                background: '#ffffff',
                height: '100%'
              }}>
                <Box sx={{ display: 'flex', alignItems: 'center', mb: 2, justifyContent: 'space-between' }}>
                  <Typography variant="h6" fontWeight={700}>
                    AI Insights
                  </Typography>
                  <Button
                    variant="contained"
                    startIcon={<AutoAwesomeIcon />}
                    onClick={handleAnalyze}
                    disabled={analyzing}
                    sx={{
                      borderRadius: '50px',
                      textTransform: 'none',
                      background: 'linear-gradient(45deg, #2563eb, #9333ea)',
                      boxShadow: '0 4px 14px 0 rgba(147, 51, 234, 0.39)',
                      '&:hover': {
                        background: 'linear-gradient(45deg, #1d4ed8, #7e22ce)',
                      }
                    }}
                  >
                    {analyzing ? 'Analyzing...' : 'Generate New Insight'}
                  </Button>
                </Box>

                <Box sx={{ overflowX: 'auto', maxHeight: 600, overflowY: 'auto' }}>
                  <table style={{ width: '100%', borderCollapse: 'collapse', borderRadius: '8px', overflow: 'hidden' }}>
                    <thead style={{ position: 'sticky', top: 0, background: '#f3f4f6', zIndex: 1 }}>
                      <tr style={{ borderBottom: '2px solid #e5e7eb' }}>
                        <th style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937', width: '120px' }}>Date</th>
                        <th style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937', width: '100px' }}>Weight</th>
                        <th style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937', width: '140px' }}>Injection</th>
                        <th style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937' }}>AI Insight</th>
                      </tr>
                    </thead>
                    <tbody>
                      {data?.slice().reverse().map((row, i) => (
                        <tr key={i} style={{ borderBottom: '1px solid #e5e7eb', background: i % 2 === 0 ? '#fff' : '#f9fafb' }}>
                          <td style={{ padding: '12px', color: '#4b5563' }}>{row.date}</td>
                          <td style={{ padding: '12px', color: '#111827', fontWeight: 500 }}>{row.weight}kg</td>
                          <td style={{ padding: '12px' }}>
                            {row.injection ? (
                              <span style={{
                                background: '#fee2e2', color: '#991b1b',
                                padding: '4px 8px', borderRadius: '12px', fontSize: '0.85rem', fontWeight: 600
                              }}>
                                {row.injection}
                              </span>
                            ) : '-'}
                          </td>
                          <td style={{ padding: '12px', color: '#374151', fontSize: '0.95rem' }}>
                            {row.insight || (
                              <span style={{ color: '#9ca3af', fontStyle: 'italic' }}>Pending...</span>
                            )}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </Box>
              </Paper>
            </Box>
          </Box>

          <AIChat records={data || []} />
        </div>
      </Container>
    </Box>
  );
}
