import type { CharacterState, Locale } from "../types";
import { dict } from "../lib/i18n";
import { activeSpec } from "../lib/gearAdvisor";

interface Props {
  char: CharacterState;
  allChars: CharacterState[];
  isDemo: boolean;
  locale: Locale;
  theme: "dark" | "light";
  onSelectChar: (key: string) => void;
  onToggleLocale: () => void;
  onToggleTheme: () => void;
  onOpenSync: () => void;
}

const RADIUS = 37;
const CIRCUMFERENCE = 2 * Math.PI * RADIUS;

export function Header({
  char,
  allChars,
  isDemo,
  locale,
  theme,
  onSelectChar,
  onToggleLocale,
  onToggleTheme,
  onOpenSync,
}: Props) {
  const t = dict(locale);
  const xpPct =
    char.xp != null && char.xpMax && char.xpMax > 0
      ? Math.min(100, Math.round((char.xp / char.xpMax) * 100))
      : Math.min(100, Math.round((char.level / 60) * 100));
  const dashOffset = CIRCUMFERENCE * (1 - xpPct / 100);
  const spec = activeSpec(char);
  const subLabel = char.xpMax ? `${xpPct}% XP` : `${xpPct}%`;

  return (
    <header className="header">
      <div className="ring-svg-wrap" aria-label={`${t.paceLevel} ${char.level} (${subLabel})`}>
        <svg className="ring-svg" viewBox="0 0 86 86">
          <circle className="ring-track" cx="43" cy="43" r={RADIUS} />
          <circle
            className="ring-progress"
            cx="43"
            cy="43"
            r={RADIUS}
            strokeDasharray={CIRCUMFERENCE}
            strokeDashoffset={dashOffset}
          />
        </svg>
        <div className="ring-center">
          <span className="ring-val">{char.level}</span>
          <span className="ring-sub">{subLabel}</span>
        </div>
      </div>

      <div>
        <div className="brand-eyebrow">
          <span className="dot-live" />
          CHILLAX · {t.tagline}
          {isDemo ? ` · ${t.demoBadge}` : ""}
        </div>
        <div className="title-row">
          <h1 className="char-title">{char.name}</h1>
          {allChars.length > 1 && (
            <select
              id="char-select"
              name="char-select"
              className="char-switch"
              value={char.key}
              onChange={(e) => onSelectChar(e.target.value)}
              aria-label={t.activeChar}
            >
              {allChars.map((c) => (
                <option key={c.key} value={c.key}>
                  {c.name} · {c.level}
                </option>
              ))}
            </select>
          )}
        </div>
        <div className="char-meta">
          <span className="meta-chip accent">{char.class} · {spec}</span>
          {char.zone && <span className="meta-chip">{char.zone}</span>}
          <span className="meta-chip">{char.faction ?? "Alliance"}</span>
        </div>
      </div>

      <div className="header-actions">
        <button type="button" className="btn" onClick={onToggleLocale}>
          {locale === "fr" ? "EN" : "FR"}
        </button>
        <button type="button" className="btn" onClick={onToggleTheme}>
          {theme === "dark" ? t.themeLight : t.themeDark}
        </button>
        <button type="button" className="btn btn-accent" onClick={onOpenSync}>
          {t.syncBtn}
        </button>
      </div>
    </header>
  );
}
