'use client';

import { useState } from 'react';
import type { CSSProperties, FormEvent } from 'react';
import type { SupabaseClient } from '@supabase/supabase-js';

type Mode = 'password' | 'code';

export default function EmailLogin({ supabase }: { supabase: SupabaseClient }) {
  const [mode, setMode] = useState<Mode>('password');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [displayName, setDisplayName] = useState('');
  const [code, setCode] = useState('');
  const [codeSent, setCodeSent] = useState(false);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [signUp, setSignUp] = useState(false);

  async function run(task: () => Promise<void>) {
    setBusy(true);
    setMessage('');
    try {
      await task();
    } catch (err) {
      setMessage(err instanceof Error ? err.message : 'Something went wrong. Try again.');
    } finally {
      setBusy(false);
    }
  }

  function showCodeBox(text: string) {
    setCodeSent(true);
    setCode('');
    setMessage(text);
  }

  async function sendCode() {
    const { error } = await supabase.auth.signInWithOtp({ email: email.trim() });
    if (error) throw error;
    showCodeBox('Enter the 6-digit code sent to your email.');
  }

  async function signIn() {
    const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
    if (!error) return;
    if (error.code === 'email_not_confirmed') {
      const { error: resendError } = await supabase.auth.resend({ type: 'signup', email: email.trim() });
      if (resendError) throw resendError;
      showCodeBox('Confirm your email first. Enter the code we just sent.');
      return;
    }
    throw error;
  }

  function createAccount() {
    const name = displayName.trim().replace(/\s+/g, ' ');
    if (!name || name.length > 40 || !email.trim() || password.length < 6) {
      setMessage('Enter a display name (up to 40 characters), email, and password of at least 6 characters.');
      return;
    }
    run(async () => {
      const { data, error } = await supabase.auth.signUp({ email: email.trim(), password, options: { data: { display_name: name } } });
      if (error) throw error;
      if (!data.session) {
        showCodeBox('Enter the code sent to your email. No code? You may already have an account, so go back and sign in.');
      }
    });
  }

  function handleSubmit(e: FormEvent) {
    e.preventDefault();
    if (!codeSent && mode === 'password' && signUp) {
      createAccount();
      return;
    }
    run(async () => {
      if (codeSent) {
        const { error } = await supabase.auth.verifyOtp({
          email: email.trim(),
          token: code.trim(),
          type: 'email',
        });
        if (error) throw error;
      } else if (mode === 'code') {
        await sendCode();
      } else {
        await signIn();
      }
    });
  }

  function reset(next: Mode) {
    setMode(next);
    setCodeSent(false);
    setCode('');
    setMessage('');
    setSignUp(false);
  }

  return (
    <form onSubmit={handleSubmit} style={box}>
      <h2 style={{ margin: 0 }}>{signUp && !codeSent ? 'Create account' : 'Sign in to CHATIFY'}</h2>

      {!codeSent ? (
        <>
          {signUp && mode === 'password' && (
            <label style={label}>
              Display name
              <input style={input} type="text" autoComplete="nickname" required maxLength={40} value={displayName}
                onChange={(e) => setDisplayName(e.target.value)} />
            </label>
          )}
          <label style={label}>
            Email
            <input style={input} type="email" autoComplete="email" required value={email}
              onChange={(e) => setEmail(e.target.value)} />
          </label>
          {mode === 'password' && (
            <label style={label}>
              Password
              <input style={input} type="password" autoComplete="current-password" required minLength={6}
                value={password} onChange={(e) => setPassword(e.target.value)} />
            </label>
          )}
        </>
      ) : (
        <label style={label}>
          Code
          <input style={input} inputMode="numeric" autoComplete="one-time-code" required maxLength={6}
            value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))} />
        </label>
      )}

      <button style={primary} type="submit" disabled={busy}>
        {busy ? 'Please wait' : codeSent ? 'Verify code' : mode === 'code' ? 'Send code' : signUp ? 'Create account' : 'Sign in'}
      </button>

      {!codeSent && mode === 'password' && (
        <button style={plain} type="button" disabled={busy} onClick={() => { setSignUp((current) => !current); setMessage(''); }}>
          {signUp ? 'Back to sign in' : 'Create account'}
        </button>
      )}

      <button style={plain} type="button" disabled={busy}
        onClick={() => reset(codeSent ? mode : mode === 'password' ? 'code' : 'password')}>
        {codeSent ? 'Go back' : mode === 'password' ? 'Use an email code instead' : 'Use a password instead'}
      </button>

      {message && <p role="status" style={{ margin: 0 }}>{message}</p>}
    </form>
  );
}

const box: CSSProperties = { display: 'grid', gap: 12, width: '100%', maxWidth: 360, margin: '0 auto', padding: 24 };
const label: CSSProperties = { display: 'grid', gap: 6 };
const input: CSSProperties = { padding: 10, border: '1px solid #888', borderRadius: 8, font: 'inherit', color: 'inherit', background: 'transparent' };
const primary: CSSProperties = { padding: 12, border: 0, borderRadius: 8, background: '#2563eb', color: '#fff', font: 'inherit', cursor: 'pointer' };
const plain: CSSProperties = { padding: 4, border: 0, background: 'none', color: 'inherit', font: 'inherit', textDecoration: 'underline', cursor: 'pointer' };
