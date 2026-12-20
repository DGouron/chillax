import { dict } from "../../lib/i18n";
import type { ViewProps } from "./shared";

export function StatsView({ char, locale }: ViewProps) {
  const t = dict(locale);
  const checked = Object.values(char.etapes).filter((e) => e.done).length;
  const gold = char.money != null ? `${Math.floor(char.money / 10000)} po` : "—";
  const xpPct = char.xp != null && char.xpMax ? Math.round((char.xp / char.xpMax) * 100) : null;
  const kpis = [
    { label: t.paceLevel, value: `${char.level} / 60` },
    { label: t.paceQuests, value: String(char.completed.length) },
    { label: t.paceSteps, value: String(checked) },
    { label: t.paceGold, value: gold },
  ];
  return (
    <div className="panel">
      <div className="grid-cards">
        {kpis.map((k, i) => (
          <div key={k.label} className="step-row card-hover" style={{ animationDelay: `${i * 55}ms`, marginBottom: 0, display: "block" }}>
            <div className="brand-eyebrow">{k.label}</div>
            <div className="kpi">{k.value}</div>
          </div>
        ))}
      </div>
      {xpPct != null && (
        <div className="progress-wrap" style={{ marginTop: 22 }}>
          <div className="progress-meta">
            <span>XP {char.xp?.toLocaleString()} / {char.xpMax?.toLocaleString()}</span>
            <span>{xpPct}%</span>
          </div>
          <div className="progress-bar">
            <div className="progress-fill" style={{ width: `${xpPct}%` }} />
          </div>
        </div>
      )}
    </div>
  );
}
