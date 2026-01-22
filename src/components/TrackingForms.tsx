
'use client';

import { useState } from 'react';
import {
  Box,
  Button,
  TextField,
  Typography,
  MenuItem,
  Select,
  FormControl,
  InputLabel,
  CircularProgress,
  Alert
} from '@mui/material';
import { styled } from '@mui/material/styles';

const Input = styled('input')({
  display: 'none',
});

interface MealUploadFormProps {
  onSuccess: (data: any) => void;
}

export function MealUploadForm({ onSuccess }: MealUploadFormProps) {
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [type, setType] = useState(() => {
    const hour = new Date().getHours();
    if (hour < 12) return 'Breakfast';
    if (hour < 18) return 'Lunch';
    return 'Dinner';
  });
  const [date, setDate] = useState(new Date().toISOString().split('T')[0]);
  const [time, setTime] = useState(new Date().toTimeString().slice(0, 5));
  const [note, setNote] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<any>(null);

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    if (e.target.files && e.target.files[0]) {
      const f = e.target.files[0];
      setFile(f);
      setPreview(URL.createObjectURL(f));
      setResult(null); // Reset result on new file
    }
  };

  const handleSubmit = async () => {
    if (!file) return;
    setLoading(true);
    setError(null);

    const formData = new FormData();
    formData.append('file', file);
    formData.append('type', type);
    formData.append('date', date);
    formData.append('time', time);
    formData.append('note', note);

    try {
      const res = await fetch('/api/meals', {
        method: 'POST',
        body: formData,
      });

      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Failed to analyze');

      setResult(data.analysis);
      onSuccess(data); // Refresh parent data
    } catch (err: any) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', gap: 2, p: 2 }}>
      {!result ? (
        <>
          <Button
            component="label"
            variant="outlined"
            fullWidth
            sx={{ height: 100, display: 'flex', flexDirection: 'column', gap: 1 }}
          >
            {preview ? (
              <img src={preview} alt="Preview" style={{ maxHeight: '100%', maxWidth: '100%' }} />
            ) : (
              <>
                <Typography variant="h6">📷</Typography>
                <Typography>点击拍照 / 上传图片</Typography>
              </>
            )}
            <input
              type="file"
              accept="image/*"
              hidden
              onChange={handleFileChange}
              onClick={(e) => ((e.target as any).value = null)}
            />
          </Button>

          <Box sx={{ display: 'flex', gap: 2 }}>
            <TextField
              label="日期"
              type="date"
              value={date}
              onChange={(e) => setDate(e.target.value)}
              fullWidth
              slotProps={{ inputLabel: { shrink: true } }}
            />
            <TextField
              label="时间"
              type="time"
              value={time}
              onChange={(e) => setTime(e.target.value)}
              fullWidth
              slotProps={{ inputLabel: { shrink: true } }}
            />
          </Box>

          <FormControl fullWidth>
            <InputLabel>餐别</InputLabel>
            <Select value={type} label="餐别" onChange={(e) => setType(e.target.value)}>
              <MenuItem value="Breakfast">早餐</MenuItem>
              <MenuItem value="Lunch">午餐</MenuItem>
              <MenuItem value="Dinner">晚餐</MenuItem>
              <MenuItem value="Snack">加餐</MenuItem>
            </Select>
          </FormControl>

          <TextField
            label="备注 (可选)"
            multiline
            rows={2}
            value={note}
            onChange={(e) => setNote(e.target.value)}
            placeholder="例如：稍微有点油，吃了半碗饭..."
          />

          <Button
            variant="contained"
            onClick={handleSubmit}
            disabled={!file || loading}
            color="primary"
            size="large"
          >
            {loading ? <CircularProgress size={24} /> : "开始 AI 分析"}
          </Button>

          {error && <Alert severity="error">{error}</Alert>}
        </>
      ) : (
        <Box sx={{ textAlign: 'center' }}>
          <Typography variant="h5" gutterBottom>
            {result.conclusion}
          </Typography>
          <Typography variant="body1" align="left" sx={{ whiteSpace: 'pre-line', mb: 2 }}>
            {result.reasoning}
          </Typography>
          <Alert severity="info" sx={{ textAlign: 'left', mb: 2 }}>
            建议: {result.suggestions}
          </Alert>
          <Typography variant="caption" display="block">
            {result.nutritionEstimation}
          </Typography>
          <Button variant="outlined" onClick={() => { setResult(null); setFile(null); setPreview(null); }} sx={{ mt: 2 }}>
            再记一顿
          </Button>
        </Box>
      )}
    </Box>
  );
}

interface WeightInputFormProps {
  onSuccess: () => void;
}

export function WeightInputForm({ onSuccess }: WeightInputFormProps) {
  const [weight, setWeight] = useState('');
  const [date, setDate] = useState(new Date().toISOString().split('T')[0]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);

  const handleSubmit = async () => {
    if (!weight) return;
    setLoading(true);
    setError(null);
    setSuccessMsg(null);

    try {
      const res = await fetch('/api/weight', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ date, weight: parseFloat(weight) }),
      });

      const data = await res.json();
      if (!res.ok) {
        if (data.code === 'DUPLICATE_DATE') {
          throw new Error('该日期已有体重记录 (不支持覆盖)');
        }
        throw new Error(data.error || 'Failed to save');
      }

      setSuccessMsg('体重记录成功！');
      setWeight('');
      onSuccess();
    } catch (err: any) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', gap: 2, p: 2 }}>
      <TextField
        label="日期"
        type="date"
        value={date}
        onChange={(e) => setDate(e.target.value)}
        fullWidth
        slotProps={{ inputLabel: { shrink: true } }}
      />
      <TextField
        label="体重 (kg)"
        type="number"
        value={weight}
        onChange={(e) => setWeight(e.target.value)}
        fullWidth
        slotProps={{ htmlInput: { step: 0.1 } }}
      />

      <Button
        variant="contained"
        onClick={handleSubmit}
        disabled={!weight || loading}
        color="secondary"
        size="large"
      >
        {loading ? <CircularProgress size={24} /> : "保存体重"}
      </Button>

      {error && <Alert severity="error">{error}</Alert>}
      {successMsg && <Alert severity="success">{successMsg}</Alert>}
    </Box>
  );
}
