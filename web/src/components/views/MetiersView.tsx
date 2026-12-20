import { useState } from "react";
import type { ViewProps } from "./shared";

export function MetiersView({ plan, char, locale }: ViewProps) {
  const list = (plan.objectifs ?? []).filter((o) => !o.classe || o.classe === char.class);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const selected = list.find((o) => o.id === selectedId) ?? list[0];
  if (!selected) return null;
  const known = char.skills.find((s) => s.name === selected.skill);
  const pct = known ? Math.min(100, Math.round((known.rank / (selected.cible ?? 300)) * 100)) : 0;

  return (
    <div className="split">
      <aside className="panel sidebar">
        <div className="panel-list">
          {list.map((obj) => {
            const sk = char.skills.find((s) => s.name === obj.skill);
            return (
              <button
                key={obj.id}
                type="button"
                className={`timeline-item${selected.id === obj.id ? " selected" : ""}`}
                onClick={() => setSelectedId(obj.id)}
              >
                <span className={`pin${sk ? " now" : ""}`}>{sk ? sk.rank : "—"}</span>
                <span>
                  <span className="item-title">{obj.titre}</span>
                  <span className="item-sub">
                    {sk ? `${sk.rank}/${sk.max}` : `${obj.paliers.length} ${locale === "en" ? "steps" : "étapes"}`}
                  </span>
                </span>
              </button>
            );
          })}
        </div>
      </aside>
      <article key={selected.id} className="panel view-enter">
        <div className="brand-eyebrow">{known ? `${known.rank} / ${known.max}` : selected.skill ?? ""}</div>
        <h2 className="detail-h">{selected.titre}</h2>
        {known && (
          <div className="progress-wrap">
            <div className="progress-meta">
              <span>{known.rank} / {selected.cible ?? 300}</span>
              <span>{pct}%</span>
            </div>
            <div className="progress-bar">
              <div className="progress-fill" style={{ width: `${pct}%` }} />
            </div>
          </div>
        )}
        {selected.pourquoi && <p className="detail-why">{selected.pourquoi}</p>}
        {selected.paliers.map((pal, i) => (
          <div key={pal.id} className="step-row" style={{ animationDelay: `${Math.min(i * 25, 220)}ms` }}>
            <div>
              <strong>{pal.label}</strong>{" "}
              {(pal.de != null || pal.a != null) && (
                <span className="badge-azure">
                  {pal.de ?? "?"}–{pal.a ?? "?"}
                </span>
              )}
              {pal.recette?.nom && (
                <div className="item-sub">
                  {pal.recette.nom} {pal.recette.fois ? `×${pal.recette.fois}` : ""}
                  {pal.recette.compos?.length
                    ? ` · ${pal.recette.compos.map((c) => `${c.qte}× ${c.nom}`).join(", ")}`
                    : ""}
                </div>
              )}
            </div>
          </div>
        ))}
      </article>
    </div>
  );
}
