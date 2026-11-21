import { useState } from 'react';
import { ArrowRight, Mail, Lock, User as UserIcon, Eye, EyeOff, GraduationCap, Shield, Info } from 'lucide-react';
import { useAuth } from '@/lib/auth';
import { useRouter } from '@/lib/router';

type Mode = 'signin' | 'signup' | 'reset';

export function AuthPage() {
  const { signIn, signUp, resetPassword } = useAuth();
  const { navigate } = useRouter();
  const [mode, setMode] = useState<Mode>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [displayName, setDisplayName] = useState('');
  const [showPwd, setShowPwd] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    setLoading(true);

    if (mode === 'reset') {
      const { error: err } = await resetPassword(email);
      setLoading(false);
      if (err) { setError(err); return; }
      setSuccess('Te enviamos un correo para recuperar tu contraseña. Revisa tu bandeja de entrada.');
      return;
    }

    if (mode === 'signup') {
      if (password.length < 6) { setError('La contraseña debe tener al menos 6 caracteres.'); setLoading(false); return; }
      const { error: err } = await signUp(email, password, displayName || email.split('@')[0]);
      setLoading(false);
      if (err) { setError(translateError(err)); return; }
      navigate('/catalog');
      return;
    }

    const { error: err } = await signIn(email, password);
    setLoading(false);
    if (err) { setError(translateError(err)); return; }
    navigate('/');
  };

  const fillDemo = (type: 'student' | 'admin') => {
    if (type === 'student') { setEmail('alumno@movea.dance'); setPassword('alumno123'); }
    else { setEmail('admin@movea.dance'); setPassword('admin123'); }
    setMode('signin');
    setError(null);
  };

  return (
    <main className="auth-page">
      <div className="auth-card">
        <div className="auth-visual">
          <div className="auth-visual-overlay">
            <h2>Baila, conecta,<br /><em>vive.</em></h2>
            <p>Únete a Móvea y accede a cientos de clases de baile desde donde estés.</p>
          </div>
        </div>

        <div className="auth-form-side">
          <div className="auth-form-inner">
            <div className="section-kicker">{mode === 'signin' ? 'Bienvenida de vuelta' : mode === 'signup' ? 'Crea tu cuenta' : 'Recuperar acceso'}</div>
            <h1>{mode === 'signin' ? 'Iniciar sesión' : mode === 'signup' ? 'Regístrate' : 'Recuperar contraseña'}</h1>

            {error && <div className="auth-error">{error}</div>}
            {success && <div className="auth-success">{success}</div>}

            <form onSubmit={handleSubmit} className="auth-form">
              {mode === 'signup' && (
                <div className="input-group">
                  <UserIcon size={17} />
                  <input
                    type="text"
                    placeholder="Nombre"
                    value={displayName}
                    onChange={(e) => setDisplayName(e.target.value)}
                    required
                  />
                </div>
              )}
              <div className="input-group">
                <Mail size={17} />
                <input
                  type="email"
                  placeholder="Correo electrónico"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  required
                />
              </div>
              {mode !== 'reset' && (
                <div className="input-group">
                  <Lock size={17} />
                  <input
                    type={showPwd ? 'text' : 'password'}
                    placeholder="Contraseña"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    required
                  />
                  <button type="button" className="pwd-toggle" onClick={() => setShowPwd(!showPwd)}>
                    {showPwd ? <EyeOff size={16} /> : <Eye size={16} />}
                  </button>
                </div>
              )}

              <button type="submit" className="button button-wine full-width" disabled={loading}>
                {loading ? 'Procesando...' : (
                  <>
                    {mode === 'signin' ? 'Iniciar sesión' : mode === 'signup' ? 'Crear cuenta' : 'Enviar correo'}
                    <ArrowRight size={16} />
                  </>
                )}
              </button>
            </form>

            {mode === 'signin' && (
              <button className="text-link auth-switch" onClick={() => { setMode('reset'); setError(null); setSuccess(null); }}>
                ¿Olvidaste tu contraseña?
              </button>
            )}

            {mode !== 'signin' && (
              <button className="text-link auth-switch" onClick={() => { setMode('signin'); setError(null); setSuccess(null); }}>
                Volver a iniciar sesión
              </button>
            )}

            {mode === 'signin' && (
              <p className="auth-switch-text">
                ¿No tienes cuenta? <button onClick={() => { setMode('signup'); setError(null); }}>Regístrate</button>
              </p>
            )}
            {mode === 'signup' && (
              <p className="auth-switch-text">
                ¿Ya tienes cuenta? <button onClick={() => { setMode('signin'); setError(null); }}>Inicia sesión</button>
              </p>
            )}

            <div className="demo-accounts">
              <div className="demo-header"><Info size={14} /> Cuentas de prueba</div>
              <div className="demo-buttons">
                <button onClick={() => fillDemo('student')}><GraduationCap size={15} /> Alumna</button>
                <button onClick={() => fillDemo('admin')}><Shield size={15} /> Admin</button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </main>
  );
}

function translateError(msg: string): string {
  if (msg.includes('Invalid login credentials')) return 'Correo o contraseña incorrectos.';
  if (msg.includes('already registered')) return 'Ya existe una cuenta con este correo.';
  if (msg.includes('Password should be')) return 'La contraseña debe tener al menos 6 caracteres.';
  return msg;
}
