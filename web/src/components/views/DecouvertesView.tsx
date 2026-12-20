import { useMemo, useState } from "react";
import { dict } from "../../lib/i18n";
import type { ViewProps } from "./shared";

export function DecouvertesView({ plan, char, locale, onToggleStep }: ViewProps) {
  const t = dict(locale);
  const [revealed, setRevealed] = useState<Set<string>>(() => new Set());
  const [zone, setZone] = useState("ALL");
  const list = plan.decouvertes ?? [];
  const zones = useMemo(() => Array.from(new Set(list.map((d) => d.zone))).sort(), [list]);
  const visible = zone === "ALL" ? list : list.filter((d) => d.zone === zone);

  function toggleReveal(id: string) {
    setRevealed((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  return (
    <div>
      <div className="pill-row" style={{ marginBottom: 16 }}>
        <button type="button" className={`pill${zone === "ALL" ? " active" : ""}`} onClick={() => setZone("ALL")}>
          {locale === "en" ? "All zones" : "Toutes les zones"} ({list.length})
        </button>
        {zones.map((z) => (
          <button key={z} type="button" className={`pill${zone === z ? " active" : ""}`} onClick={() => setZone(z)}>
            {z}
          </button>
        ))}
      </div>

      <div className="grid-cards">
        {visible.map((d, i) => {
          const key = `dec-${d.id}`;
          const done = Boolean(char.etapes[key]?.done);
          const open = revealed.has(d.id);
          return (
            <article key={d.id} className="panel card-hover" style={{ animationDelay: `${Math.min(i * 30, 240)}ms` }}>
              <div className="brand-eyebrow">{d.zone} · {d.type ?? "secret"}</div>
              <h3 style={{ fontFamily: "var(--font-display)", margin: "6px 0 8px", fontSize: "1.08rem" }}>
                {d.titre ?? d.zone}
              </h3>
              <p className="detail-why" style={{ marginBottom: 10 }}>{d.indice}</p>

              <div className={`spoiler-wrap${open && d.lieu ? " open" : ""}`}>
                <div className="spoiler-inner">
                  <div className="card-accent" style={{ margin: "0 0 12px" }}>{d.lieu}</div>
                </div>
              </div>

              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 8 }}>
                <button type="button" className="btn" onClick={() => toggleReveal(d.id)}>
                  {open ? t.hide : t.reveal}
                </button>
                <label style={{ display: "flex", gap: 6, alignItems: "center", cursor: "pointer" }}>
                  <input type="checkbox" checked={done} onChange={(e) => onToggleStep(key, e.target.checked)} />
                  <span>{t.found}</span>
                </label>
              </div>
            </article>
          );
        })}
      </div>
    </div>
  );
}
