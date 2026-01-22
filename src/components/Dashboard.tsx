
"use client";

import { useEffect, useState } from 'react';
import { HealthRecord, MealRecord } from '@/lib/types';
import WeightChart from './WeightChart';
import AIChat from './AIChat';
import {
  Box, Typography, CircularProgress, Container, Button, Paper,
  Fab, Dialog, DialogTitle, DialogContent, Tabs, Tab,
  Collapse, IconButton, Chip
} from '@mui/material';
import AutoAwesomeIcon from '@mui/icons-material/AutoAwesome';
import AddIcon from '@mui/icons-material/Add';
import KeyboardArrowDownIcon from '@mui/icons-material/KeyboardArrowDown';
import KeyboardArrowUpIcon from '@mui/icons-material/KeyboardArrowUp';
import RestaurantIcon from '@mui/icons-material/Restaurant';
import LocalDiningIcon from '@mui/icons-material/LocalDining';
import { MealUploadForm, WeightInputForm } from './TrackingForms';

export default function Dashboard() {
  const [data, setData] = useState<HealthRecord[] | null>(null);
  const [meals, setMeals] = useState<MealRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [analyzing, setAnalyzing] = useState(false);

  // Dialog State
  const [open, setOpen] = useState(false);
  const [tabIndex, setTabIndex] = useState(0);

  const fetchData = () => {
    setLoading(true);
    fetch('/api/data', { cache: 'no-store' })
      .then((res) => res.json())
      .then((res) => {
        if (res.records) setData(res.records);
        if (res.meals) setMeals(res.meals);
      })
      .catch((err) => console.error(err))
      .finally(() => setLoading(false));
  };

  useEffect(() => {
    fetchData();
  }, []);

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
        fetchData();
      }
    } catch (err) {
      console.error(err);
    } finally {
      setAnalyzing(false);
    }
  };

  const handleFormSuccess = () => {
    setOpen(false); // Close dialog
    fetchData(); // Refresh data
  };

  if (loading && !data) {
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
                    Health & Meals Log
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
                      '&:hover': { background: 'linear-gradient(45deg, #1d4ed8, #7e22ce)' }
                    }}
                  >
                    {analyzing ? 'Analyzing...' : 'Generate Insight'}
                  </Button>
                </Box>

                <Box sx={{ overflowX: 'auto', maxHeight: 800, overflowY: 'auto' }}>
                  <DataMealsTable data={data || []} meals={meals} />
                </Box>
              </Paper>
            </Box>
          </Box>

          <AIChat records={data || []} />
        </div>
      </Container>

      {/* Floating Action Button */}
      <Fab
        color="primary"
        aria-label="add"
        sx={{ position: 'fixed', bottom: 32, right: 32 }}
        onClick={() => setOpen(true)}
      >
        <AddIcon />
      </Fab>

      {/* Dialog for Forms */}
      <Dialog open={open} onClose={() => setOpen(false)} fullWidth maxWidth="sm">
        <DialogTitle>Add New Record</DialogTitle>
        <Box sx={{ borderBottom: 1, borderColor: 'divider' }}>
          <Tabs value={tabIndex} onChange={(e, v) => setTabIndex(v)} centered>
            <Tab label="Log Meal" />
            <Tab label="Log Weight" />
          </Tabs>
        </Box>
        <DialogContent>
          {tabIndex === 0 ? (
            <MealUploadForm onSuccess={handleFormSuccess} />
          ) : (
            <WeightInputForm onSuccess={handleFormSuccess} />
          )}
        </DialogContent>
      </Dialog>
    </Box>
  );
}

function DataMealsTable({ data, meals }: { data: HealthRecord[]; meals: MealRecord[] }) {
  // Define the grid template for strict alignment
  const gridTemplate = '50px 140px 100px 120px 1fr';

  return (
    <div style={{ width: '100%', borderRadius: '8px', overflow: 'hidden', border: '1px solid #e5e7eb' }}>
      {/* Header */}
      <div style={{
        display: 'grid',
        gridTemplateColumns: gridTemplate,
        background: '#f3f4f6',
        borderBottom: '2px solid #e5e7eb',
        position: 'sticky',
        top: 0,
        zIndex: 1
      }}>
        <div style={{ padding: '12px' }}></div>
        <div style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937' }}>Date</div>
        <div style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937' }}>Weight</div>
        <div style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937' }}>Injection</div>
        <div style={{ padding: '12px', textAlign: 'left', fontWeight: 600, color: '#1f2937' }}>AI Insight</div>
      </div>

      {/* Body */}
      <div style={{ background: '#fff' }}>
        {(() => {
          // Get all unique dates from both records and meals
          const allDates = Array.from(new Set([
            ...data.map(r => r.date),
            ...meals.map(m => m.date)
          ])).sort((a, b) => new Date(a).getTime() - new Date(b).getTime());

          return allDates.slice().reverse().map((date, i) => {
            // Find existing record or create placeholder
            const existingRecord = data.find(r => r.date === date);
            const row: HealthRecord = existingRecord || {
              date,
              weight: 0, // Placeholder
              height: 0,
              bmi: 0,
              bodyType: '-',
              rowIndex: -1,
              hasMeal: false
            };
            const dayMeals = meals.filter(m => m.date === date);

            return <Row key={i} row={row} meals={dayMeals} index={i} gridTemplate={gridTemplate} />;
          });
        })()}
      </div>
    </div>
  );
}

function Row({ row, meals, index, gridTemplate }: { row: HealthRecord; meals: MealRecord[]; index: number; gridTemplate: string }) {
  const [open, setOpen] = useState(false);
  const hasMeals = meals.length > 0;

  return (
    <div style={{ background: index % 2 === 0 ? '#fff' : '#f9fafb', borderBottom: '1px solid #e5e7eb' }}>
      {/* Row Content */}
      <div style={{
        display: 'grid',
        gridTemplateColumns: gridTemplate,
        alignItems: 'center'
      }}>
        {/* Expand Icon */}
        <div style={{ padding: '12px' }}>
          {hasMeals && (
            <IconButton aria-label="expand row" size="small" onClick={() => setOpen(!open)}>
              {open ? <KeyboardArrowUpIcon /> : <KeyboardArrowDownIcon />}
            </IconButton>
          )}
        </div>
        {/* Date */}
        <div style={{ padding: '12px', color: '#4b5563', whiteSpace: 'nowrap' }}>
          {row.date}
          {hasMeals && <LocalDiningIcon fontSize="small" color="action" sx={{ verticalAlign: 'middle', ml: 1, opacity: 0.6 }} />}
        </div>
        {/* Weight */}
        <div style={{ padding: '12px', color: '#111827', fontWeight: 500 }}>
          {row.weight > 0 ? `${row.weight}kg` : '-'}
        </div>
        {/* Injection */}
        <div style={{ padding: '12px' }}>
          {row.injection ? (
            <span style={{
              background: '#fee2e2', color: '#991b1b',
              padding: '4px 8px', borderRadius: '12px', fontSize: '0.85rem', fontWeight: 600
            }}>
              {row.injection}
            </span>
          ) : '-'}
        </div>
        {/* AI Insight */}
        <div style={{ padding: '12px', color: '#374151', fontSize: '0.95rem' }}>
          {row.insight || (row.weight > 0 ? <span style={{ color: '#9ca3af', fontStyle: 'italic' }}>Pending...</span> : '-')}
        </div>
      </div>

      {/* Collapsible Meals Section */}
      <Collapse in={open} timeout="auto" unmountOnExit>
        <Box sx={{ margin: 1, ml: 8 }}>
          <Typography variant="h6" gutterBottom component="div" sx={{ mt: 2, mb: 1 }}>
            Meals
          </Typography>
          <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-4">
            {meals.map((meal, idx) => (
              <div key={idx}>
                <Paper variant="outlined" sx={{ p: 2, borderRadius: 2 }}>
                  <Box sx={{ display: 'flex', justifyContent: 'space-between', mb: 1 }}>
                    <Typography variant="subtitle2" color="primary">{meal.type} @ {meal.time}</Typography>
                    <Chip
                      label={meal.conclusion}
                      size="small"
                      color={meal.conclusion.includes('🟢') ? 'success' : meal.conclusion.includes('🟡') ? 'warning' : 'error'}
                    />
                  </Box>
                  <Box sx={{ mb: 1, height: 150, overflow: 'hidden', borderRadius: 1, display: 'flex', justifyContent: 'center', bgcolor: '#eee' }}>
                    {meal.imageUrl && <img src={meal.imageUrl} alt="Meal" style={{ height: '100%', objectFit: 'cover' }} />}
                </Box>
                  <Typography variant="body2" sx={{ whiteSpace: 'pre-line', fontSize: '0.85rem' }}>
                    {meal.reasoning?.split('\n')[0]}...
                  </Typography>
              </Paper>
              </div>
            ))}
          </div>
        </Box>
      </Collapse>
    </div>
  );
}
