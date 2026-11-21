import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';

interface RouterContextValue {
  path: string;
  navigate: (to: string) => void;
}

const RouterContext = createContext<RouterContextValue>({ path: '/', navigate: () => {} });

function getHashPath(): string {
  const hash = window.location.hash.replace(/^#/, '');
  return hash || '/';
}

export function RouterProvider({ children }: { children: ReactNode }) {
  const [path, setPath] = useState<string>(getHashPath());

  useEffect(() => {
    const onChange = () => {
      setPath(getHashPath());
      window.scrollTo(0, 0);
    };
    window.addEventListener('hashchange', onChange);
    return () => window.removeEventListener('hashchange', onChange);
  }, []);

  const navigate = (to: string) => {
    window.location.hash = to;
  };

  return <RouterContext.Provider value={{ path, navigate }}>{children}</RouterContext.Provider>;
}

export function useRouter() {
  return useContext(RouterContext);
}

export function parseRoute(path: string): { name: string; params: Record<string, string> } {
  const clean = path.split('?')[0];
  const parts = clean.split('/').filter(Boolean);

  if (parts.length === 0) return { name: 'home', params: {} };
  if (parts[0] === 'catalog') return { name: 'catalog', params: {} };
  if (parts[0] === 'course' && parts[1]) return { name: 'course', params: { id: parts[1] } };
  if (parts[0] === 'auth') return { name: 'auth', params: {} };
  if (parts[0] === 'my-courses') return { name: 'my-courses', params: {} };
  if (parts[0] === 'learn' && parts[1]) return { name: 'learn', params: { courseId: parts[1], lessonId: parts[2] || '' } };
  if (parts[0] === 'profile') return { name: 'profile', params: {} };
  if (parts[0] === 'admin') return { name: 'admin', params: {} };

  return { name: 'home', params: {} };
}
