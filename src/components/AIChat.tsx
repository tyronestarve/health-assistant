"use client";

import React, { useState, useRef, useEffect } from 'react';
import {
  Box,
  Paper,
  Typography,
  TextField,
  Button,
  Avatar,
  CircularProgress,
  IconButton
} from '@mui/material';
import SendIcon from '@mui/icons-material/Send';
import SmartToyIcon from '@mui/icons-material/SmartToy';
import PersonIcon from '@mui/icons-material/Person';
import ReactMarkdown from 'react-markdown';
import { HealthRecord } from '@/lib/types';

interface Message {
  role: 'user' | 'model';
  text: string;
}

interface AIChatProps {
  records?: HealthRecord[];
}

export default function AIChat({ records = [] }: AIChatProps) {
  const [messages, setMessages] = useState<Message[]>([
    { role: 'model', text: '你好！我是你的专属代谢矫正专家。关于你的饮食、用药或身体反应，随时问我。' }
  ]);
  const [input, setInput] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const messagesEndRef = useRef<null | HTMLDivElement>(null);

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: "smooth" });
  };

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  const handleSend = async () => {
    if (!input.trim() || isLoading) return;

    const userMessage: Message = { role: 'user', text: input };
    setMessages(prev => [...prev, userMessage]);
    setInput('');
    setIsLoading(true);

    try {
      const response = await fetch('/api/chat', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          messages: [...messages, userMessage].map(m => ({ role: m.role, text: m.text })), // Send history
          records: records // Send full history
        }),
      });

      const data = await response.json();

      if (data.error) {
        throw new Error(data.error);
      }

      setMessages(prev => [...prev, { role: 'model', text: data.text }]);
    } catch (error) {
      console.error('Chat error:', error);
      setMessages(prev => [...prev, { role: 'model', text: '抱歉，我现在有点累，请稍后再试。' }]);
    } finally {
      setIsLoading(false);
    }
  };

  const [isOpen, setIsOpen] = useState(false);

  // ... (keep handleSend etc.)

  return (
    <>
      {/* Floating Action Button */}
      <Box sx={{ position: 'fixed', bottom: 24, right: 24, zIndex: 2000 }}>
        <IconButton
          onClick={() => setIsOpen(!isOpen)}
          sx={{
            width: 56,
            height: 56,
            bgcolor: '#8b5cf6',
            color: 'white',
            boxShadow: '0 4px 12px rgba(139, 92, 246, 0.4)',
            '&:hover': { bgcolor: '#7c3aed' },
            transition: 'all 0.3s ease',
            transform: isOpen ? 'rotate(45deg)' : 'rotate(0deg)'
          }}
        >
          {isOpen ? (
            <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
          ) : (
            <SmartToyIcon />
          )}
        </IconButton>
      </Box>

      {/* Chat Window */}
      {isOpen && (
        <Paper
          elevation={4}
          sx={{
            position: 'fixed',
            bottom: 100,
            right: 24,
            width: { xs: 'calc(100vw - 48px)', sm: 400 },
            height: 600,
            maxHeight: 'calc(100vh - 120px)',
            display: 'flex',
            flexDirection: 'column',
            borderRadius: '24px',
            overflow: 'hidden',
            background: '#ffffff',
            border: '1px solid #e5e7eb',
            zIndex: 2000,
            animation: 'slideUp 0.3s ease-out',
            '@keyframes slideUp': {
              from: { opacity: 0, transform: 'translateY(20px)' },
              to: { opacity: 1, transform: 'translateY(0)' }
            }
          }}
        >
          {/* Header */}
          <Box sx={{ p: 2, borderBottom: '1px solid #f3f4f6', bgcolor: '#fafafa', display: 'flex', alignItems: 'center', gap: 2 }}>
            <Avatar sx={{ bgcolor: '#8b5cf6' }}>
              <SmartToyIcon />
            </Avatar>
            <Box>
              <Typography variant="subtitle1" fontWeight={700} color="#1f2937">
                Health Coach AI
              </Typography>
              <Typography variant="caption" color="#6b7280">
                Based on your metabolic profile
              </Typography>
            </Box>
          </Box>

          {/* Messages Area */}
          <Box sx={{ flex: 1, overflowY: 'auto', p: 3, display: 'flex', flexDirection: 'column', gap: 2, bgcolor: '#f9fafb' }}>
            {messages.map((msg, index) => (
              <Box
                key={index}
                sx={{
                  display: 'flex',
                  gap: 2,
                  flexDirection: msg.role === 'user' ? 'row-reverse' : 'row',
                  alignItems: 'flex-start'
                }}
              >
                <Avatar
                  sx={{
                    width: 32,
                    height: 32,
                    bgcolor: msg.role === 'user' ? '#3b82f6' : '#8b5cf6',
                    mt: 0.5
                  }}
                >
                  {msg.role === 'user' ? <PersonIcon fontSize="small" /> : <SmartToyIcon fontSize="small" />}
                </Avatar>

                <Box
                  sx={{
                    maxWidth: '80%',
                    p: 2,
                    borderRadius: '16px',
                    bgcolor: msg.role === 'user' ? '#3b82f6' : '#ffffff',
                    color: msg.role === 'user' ? '#ffffff' : '#1f2937',
                    borderTopRightRadius: msg.role === 'user' ? 0 : '16px',
                    borderTopLeftRadius: msg.role === 'model' ? 0 : '16px',
                    boxShadow: msg.role === 'model' ? '0 2px 4px rgba(0,0,0,0.05)' : 'none',
                    '& p': { m: 0 } // Reset markdown p margin
                  }}
                >
                  {msg.role === 'model' ? (
                    <ReactMarkdown>{msg.text}</ReactMarkdown>
                  ) : (
                    <Typography variant="body1">{msg.text}</Typography>
                  )}
                </Box>
              </Box>
            ))}
            {isLoading && (
              <Box sx={{ display: 'flex', gap: 2 }}>
                <Avatar sx={{ width: 32, height: 32, bgcolor: '#8b5cf6' }}>
                  <SmartToyIcon fontSize="small" />
                </Avatar>
                <Box sx={{ p: 2, bgcolor: '#ffffff', borderRadius: '16px', borderTopLeftRadius: 0 }}>
                  <CircularProgress size={20} sx={{ color: '#8b5cf6' }} />
                </Box>
              </Box>
            )}
            <div ref={messagesEndRef} />
          </Box>

          {/* Input Area */}
          <Box sx={{ p: 2, bgcolor: '#ffffff', borderTop: '1px solid #f3f4f6' }}>
            <Box sx={{ display: 'flex', gap: 1 }}>
              <TextField
                fullWidth
                placeholder="Ask about your diet, symptoms, or plan..."
                variant="outlined"
                size="small"
                value={input}
                onChange={(e) => setInput(e.target.value)}
                onKeyPress={(e) => e.key === 'Enter' && handleSend()}
                disabled={isLoading}
                sx={{
                  '& .MuiOutlinedInput-root': {
                    borderRadius: '12px',
                    bgcolor: '#f9fafb',
                    '& fieldset': { borderColor: '#e5e7eb' },
                    '&:hover fieldset': { borderColor: '#d1d5db' },
                    '&.Mui-focused fieldset': { borderColor: '#8b5cf6' }
                  }
                }}
              />
              <IconButton
                onClick={handleSend}
                disabled={!input.trim() || isLoading}
                sx={{
                  bgcolor: '#8b5cf6',
                  color: 'white',
                  borderRadius: '12px',
                  width: 40,
                  height: 40,
                  '&:hover': { bgcolor: '#7c3aed' },
                  '&.Mui-disabled': { bgcolor: '#e5e7eb', color: '#9ca3af' }
                }}
              >
                <SendIcon fontSize="small" />
              </IconButton>
            </Box>
          </Box>
        </Paper>
      )}
    </>
  );
}
