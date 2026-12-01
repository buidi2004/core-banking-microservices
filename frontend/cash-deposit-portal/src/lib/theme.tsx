/**
 * ThemeProvider thay thế next-themes (không có Next.js trong portal).
 * Giữ đúng hành vi của template: attribute="class", default "system",
 * disableTransitionOnChange khi đổi theme, hotkey phím "d" để toggle.
 */
import * as React from 'react';

export type Theme = 'light' | 'dark' | 'system';
export type ResolvedTheme = 'light' | 'dark';

type ThemeContextValue = {
  theme: Theme;
  resolvedTheme: ResolvedTheme;
  setTheme: (theme: Theme) => void;
};

const STORAGE_KEY = 'senhong_portal_theme';

const ThemeContext = React.createContext<ThemeContextValue | null>(null);

function isTypingTarget(target: EventTarget | null): boolean {
  if (!(target instanceof HTMLElement)) return false;
  return (
    target.isContentEditable ||
    target.tagName === 'INPUT' ||
    target.tagName === 'TEXTAREA' ||
    target.tagName === 'SELECT'
  );
}

function disableTransitionsTemporarily(): () => void {
  const style = document.createElement('style');
  style.appendChild(
    document.createTextNode('*,*::before,*::after{transition:none!important}')
  );
  document.head.appendChild(style);
  return () => {
    // Force reflow rồi gỡ để không giữ transition:none vĩnh viễn
    window.getComputedStyle(document.body).opacity;
    document.head.removeChild(style);
  };
}

export function ThemeProvider({ children }: { children: React.ReactNode }) {
  const [theme, setThemeState] = React.useState<Theme>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (saved === 'light' || saved === 'dark' || saved === 'system') return saved;
    } catch {
      /* ignore */
    }
    return 'system';
  });

  const [resolvedTheme, setResolvedTheme] = React.useState<ResolvedTheme>('light');

  React.useEffect(() => {
    const mql = window.matchMedia('(prefers-color-scheme: dark)');
    const apply = (disableTransition: boolean) => {
      const restore = disableTransition ? disableTransitionsTemporarily() : null;
      const resolved: ResolvedTheme =
        theme === 'system' ? (mql.matches ? 'dark' : 'light') : theme;
      setResolvedTheme(resolved);
      document.documentElement.classList.toggle('dark', resolved === 'dark');
      document.documentElement.style.colorScheme = resolved;
      restore?.();
    };
    apply(true);
    if (theme === 'system') {
      const onChange = () => apply(true);
      mql.addEventListener('change', onChange);
      return () => {
        mql.removeEventListener('change', onChange);
      };
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [theme]);

  const setTheme = React.useCallback((next: Theme) => {
    setThemeState(next);
    try {
      localStorage.setItem(STORAGE_KEY, next);
    } catch {
      /* ignore */
    }
  }, []);

  // Hotkey "d" như template (bỏ qua khi đang gõ hoặc giữ modifier)
  React.useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.defaultPrevented || event.repeat) return;
      if (event.metaKey || event.ctrlKey || event.altKey) return;
      if (event.key.toLowerCase() !== 'd') return;
      if (isTypingTarget(event.target)) return;
      setTheme(resolvedTheme === 'dark' ? 'light' : 'dark');
    }
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [resolvedTheme, setTheme]);

  const value = React.useMemo(
    () => ({ theme, resolvedTheme, setTheme }),
    [theme, resolvedTheme, setTheme]
  );

  return <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>;
}

export function useTheme(): ThemeContextValue {
  const ctx = React.useContext(ThemeContext);
  if (!ctx) {
    throw new Error('useTheme must be used inside a <ThemeProvider>');
  }
  return ctx;
}
