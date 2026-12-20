import { dict } from "../../lib/i18n";
import { activeSpec, specLabel, specOptionsFor } from "../../lib/gearAdvisor";
import type { ViewProps } from "./shared";

export function PersosView({ plan, allChars, char, locale, onSelectChar, onChangeSpec, onPinGoal, onToggleGuideAlways }: ViewProps) {
  const t = dict(locale);
  const specChoices = specOptionsFor(char.class, locale);
  const currentSpec = activeSpec(char);
  const order =
    plan.talentOrders?.[char.class]?.[currentSpec] ??
    (plan.talentClasse === char.class ? plan.talentOrder : undefined);
  const talentEntries = order
    ? Object.entries(order)
        .map(([lv, name]) => [Number(lv), name] as const)
        .sort((a, b) => a[0] - b[0])
    : [];
  const nextTalent = order?.[String(char.level + 1)];

  return (
    <div className="panel">
      <h2 className="detail-h">{t.charsHeading}</h2>
      <p className="detail-why">{t.charsHint}</p>
      <div className="grid-cards">
        {allChars.map((c, i) => {
          const active = c.key === char.key;
          return (
            <button
              key={c.key}
              type="button"
              className={`panel card-hover${active ? " card-accent" : ""}`}
              style={{ textAlign: "left", margin: 0, animationDelay: `${i * 60}ms` }}
              onClick={() => onSelectChar(c.key)}
            >
              <div className="brand-eyebrow">{c.class} · {c.faction ?? "Alliance"}</div>
              <div style={{ fontFamily: "var(--font-display)", fontSize: "1.22rem", margin: "4px 0" }}>{c.name}</div>
              <div className="item-sub">
                {t.paceLevel} {c.level} · {c.zone ?? "—"}
              </div>
              {active && <div className="badge-accent" style={{ marginTop: 8 }}>{t.activeChar}</div>}
            </button>
          );
        })}
      </div>

      {specChoices.length > 0 && (
        <>
          <div className="section-h">{t.specLabel} ({char.class})</div>
          <div className="pill-row">
            {specChoices.map((s) => (
              <button
                key={s.id}
                type="button"
                className={`pill${currentSpec === s.id ? " active" : ""}`}
                onClick={() => onChangeSpec(s.id)}
              >
                {s.label}
              </button>
            ))}
          </div>
        </>
      )}

      <div className="section-h">{locale === "en" ? "Adaptive guide settings (synced to game)" : "Réglages du guidage (synchronisés vers le jeu)"}</div>
      <div className="pill-row">
        <button
          type="button"
          className={`pill${char.guideAlways ? " active" : ""}`}
          onClick={() => onToggleGuideAlways(!char.guideAlways)}
        >
          {locale === "en" ? "Floating arrow in normal mode" : "Flèche flottante en route normale"}: {char.guideAlways ? "ON" : "OFF"}
        </button>
        {char.pin && (
          <button type="button" className="pill" onClick={() => onPinGoal(undefined)}>
            {locale === "en" ? `Unpin "${char.pin}" (back to Auto)` : `Désépingler « ${char.pin} » (retour Auto)`}
          </button>
        )}
      </div>

      {talentEntries.length > 0 && (
        <>
          <div className="section-h">
            {locale === "en"
              ? `Talents 10–60 (${specLabel(currentSpec, locale)})`
              : `Ordre des talents 10–60 (${specLabel(currentSpec, locale)})`}
          </div>
          {nextTalent && (
            <div className="card-accent">
              <div className="badge-accent">
                {locale === "en" ? `Next point · Level ${char.level + 1}` : `Prochain point · Niveau ${char.level + 1}`}
              </div>
              <strong style={{ display: "block", marginTop: 4 }}>{nextTalent}</strong>
            </div>
          )}
          <div className="chain-row">
            {talentEntries.map(([lv, name]) => {
              const spent = lv <= char.level;
              const isNext = lv === char.level + 1;
              return (
                <span
                  key={lv}
                  className={`chain-node${spent ? " done" : ""}`}
                  style={isNext ? { borderColor: "var(--accent)", color: "var(--accent)", background: "var(--accent-soft)" } : undefined}
                >
                  <span className="num">{lv}</span> · {name}
                </span>
              );
            })}
          </div>
        </>
      )}
    </div>
  );
}
