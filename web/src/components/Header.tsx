import type { CharacterState, Locale } from "../types";
import { dict } from "../lib/i18n";
import { activeSpec } from "../lib/gearAdvisor";

interface Props {
  char: CharacterState;
  isDemo: boolean;
  locale: Locale;
  theme: "dark" | "light";
  onToggleLocale: () => void;
  onToggleTheme: () => void;
  onOpenSync: () => void;
}

export function Header({
  char,
  isDemo,
  locale,
  theme,
  onToggleLocale,
  onToggleTheme,
  onOpenSync,
}: Props) {
  const t = dict(locale);
  const pct = Math.min(100, Math.round((char.level / 60) * 100));
  const spec = activeSpec(char);
  return (
    <header className="header">
      <div className="ring" style={{ "--pct": pct } as React.CSSProperties} aria-label={`${t.paceLevel} ${char.level}`}>
        <span className="ring-val">{char.level}</span>
      </div>
      <div>
        <div className="brand-eyebrow">
          CHILLAX · {t.tagline}
          {isDemo ? ` · [${t.demoBadge}]` : ""}
        </div>
        <h1 className="char-title">{char.name}</h1>
        <div className="char-meta">
          <span>{char.class}</span>
          <span>
            {t.specLabel}: <strong>{spec}</strong>
          </span>
          {char.zone && <span>{char.zone}</span>}
          <span>{char.faction ?? "Alliance"}</span>
        </div>
      </div>
      <div className="header-actions">
        <button type="button" className="btn" onClick={onToggleLocale}>
          {locale === "fr" ? "EN" : "FR"}
        </button>
        <button type="button" className="btn" onClick={onToggleTheme}>
          {theme === "dark" ? t.themeLight : t.themeDark}
        </button>
        <button type="button" className="btn btn-gold" onClick={onOpenSync}>
          {t.syncBtn}
        </button>
      </div>
    </header>
  );
}
