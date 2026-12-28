import { useState, type FormEvent } from 'react';
import { Eye, EyeOff, ShieldCheck } from 'lucide-react';
import { registerPreRegisteredAdmin, signInAdmin } from '../adminService';
import type { UserProfile } from '../types';

interface LoginViewProps {
  onSignedIn: (profile: UserProfile) => void;
}

export function LoginView({ onSignedIn }: LoginViewProps) {
  const [isCreateMode, setIsCreateMode] = useState(false);
  const [identifier, setIdentifier] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (loading) return;

    setLoading(true);
    setError(null);

    try {
      const profile = isCreateMode
        ? await registerPreRegisteredAdmin(identifier, email, password)
        : await signInAdmin(identifier, password);
      onSignedIn(profile);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in. Please try again.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="auth-page">
      <section className="auth-card" aria-labelledby="login-title">
        <div className="auth-brand">
          <div className="brand-icon" aria-hidden="true">
            <ShieldCheck size={28} />
          </div>
          <h1 id="login-title">Admin Web Dashboard</h1>
          <p>
            {isCreateMode
              ? 'Enter your Admin ID, then choose your own email & password'
              : 'Campus Bus Tracker · Administrators Only'}
          </p>
        </div>

        <form className="form-stack" onSubmit={handleSubmit}>
          <div className="field">
            <label htmlFor="admin-identifier">
              {isCreateMode ? 'Admin ID' : 'Admin ID or Email'}
            </label>
            <input
              id="admin-identifier"
              name="username"
              type="text"
              autoComplete="username"
              spellCheck={false}
              autoCapitalize="none"
              enterKeyHint="next"
              placeholder={isCreateMode ? 'e.g. ADMIN01' : 'e.g. ADMIN01 or admin@email.com'}
              value={identifier}
              onChange={(e) => setIdentifier(e.target.value)}
              disabled={loading}
              required
            />
          </div>

          {isCreateMode && (
            <div className="field">
              <label htmlFor="admin-email">Your Email</label>
              <input
                id="admin-email"
                name="email"
                type="email"
                autoComplete="email"
                spellCheck={false}
                enterKeyHint="next"
                placeholder="admin@email.com"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                disabled={loading}
                required
              />
            </div>
          )}

          <div className="field">
            <label htmlFor="admin-password">
              {isCreateMode ? 'Choose Password' : 'Password'}
            </label>
            <div className="password-row">
              <input
                id="admin-password"
                name="password"
                type={showPassword ? 'text' : 'password'}
                autoComplete={isCreateMode ? 'new-password' : 'current-password'}
                enterKeyHint="done"
                minLength={isCreateMode ? 6 : undefined}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                disabled={loading}
                required
              />
              <button
                type="button"
                className="password-toggle"
                aria-label={showPassword ? 'Hide password' : 'Show password'}
                onClick={() => setShowPassword((prev) => !prev)}
              >
                {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
            </div>
          </div>

          {error && (
            <div className="error-banner" role="alert">
              {error}
            </div>
          )}

          <button type="submit" className="btn btn-primary btn-full" disabled={loading}>
            {loading
              ? isCreateMode
                ? 'Creating account...'
                : 'Signing in...'
              : isCreateMode
                ? 'Create Account'
                : 'Sign In'}
          </button>

          <button
            type="button"
            className="btn btn-full"
            disabled={loading}
            onClick={() => {
              setIsCreateMode((prev) => !prev);
              setError(null);
            }}
          >
            {isCreateMode
              ? 'Already have an account? Sign In'
              : 'First time? Create Account'}
          </button>
        </form>
      </section>
    </main>
  );
}
