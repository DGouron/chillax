import { useMemo, useState } from "react";
import { dict } from "../../lib/i18n";
import { activeSpec, bestReward } from "../../lib/gearAdvisor";
import type { ViewProps } from "./shared";

export function LivresView({ plan, char, locale }: ViewProps) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  const [query, setQuery] = useState("");
  const [filter, setFilter] = useState<"all" | "todo" | "done">("all");
  const books = plan.livres?.livres ?? [];
  const tiers = plan.livres?.paliers ?? [];
  const spec = activeSpec(char);
  const doneCount = books.filter((b) => completed.has(b.quete)).length;
  const pct = books.length ? Math.round((doneCount / books.length) * 100) : 0;

  const filtered = books.filter((b) => {
    const done = completed.has(b.quete);
    if (filter === "done" && !done) return false;
    if (filter === "todo" && done) return false;
    const q = query.trim().toLowerCase();
    if (!q) return true;
    const name = (b.nom ?? b.titre ?? "").toLowerCase();
    const z = (b.zone ?? b.lieux?.[0]?.zone ?? b.ou?.[0]?.zone ?? "").toLowerCase();
    return name.includes(q) || z.includes(q);
  });

  return (
    <div className="panel">
      <div className="brand-eyebrow">
        {doneCount} / {books.length} {t.booksCount} · {t.specLabel}: {spec}
      </div>
      <div className="progress-wrap">
        <div className="progress-meta">
          <span>{t.booksTiers}</span>
          <span>{pct}%</span>
        </div>
        <div className="progress-bar">
          <div className="progress-fill" style={{ width: `${pct}%` }} />
        </div>
      </div>

      <div className="grid-cards">
        {tiers.map((tier, i) => {
          const rec = bestReward(tier.recompenses, char);
          return (
            <div key={tier.livres} className="card-accent card-hover" style={{ margin: 0, animationDelay: `${i * 55}ms` }}>
              <div className="badge-accent">{tier.livres} {locale === "en" ? "books" : "livres"}</div>
              {rec && (
                <div style={{ marginTop: 6 }}>
                  ★ <strong>{rec.nom}</strong> <span className="item-sub" style={{ display: "inline" }}>({t.booksRecommended})</span>
                </div>
              )}
              <div className="item-sub" style={{ marginTop: 6 }}>
                {(tier.recompenses ?? []).map((r) => r.nom).join(" · ")}
              </div>
            </div>
          );
        })}
      </div>

      <div style={{ display: "flex", flexWrap: "wrap", gap: 10, justifyContent: "space-between", alignItems: "center", marginTop: 22 }}>
        <div className="pill-row">
          {(["all", "todo", "done"] as const).map((f) => (
            <button key={f} type="button" className={`pill${filter === f ? " active" : ""}`} onClick={() => setFilter(f)}>
              {f === "all" ? (locale === "en" ? "All" : "Tous") : f === "todo" ? (locale === "en" ? "Missing" : "À trouver") : (locale === "en" ? "Found" : "Trouvés")}
            </button>
          ))}
        </div>
        <input
          id="books-search"
          name="books-search"
          type="search"
          className="search-input"
          style={{ maxWidth: 260 }}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder={locale === "en" ? "Search book or zone..." : "Chercher un livre ou une zone..."}
        />
      </div>

      <div style={{ overflowX: "auto", marginTop: 10 }}>
        <table className="table">
          <thead>
            <tr>
              <th>{locale === "en" ? "Book" : "Livre"}</th>
              <th>Zone</th>
              <th>XP</th>
              <th>{locale === "en" ? "State" : "État"}</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((b) => {
              const done = completed.has(b.quete);
              return (
                <tr key={b.quete}>
                  <td>{b.nom ?? b.titre ?? `#${b.quete}`}</td>
                  <td>{b.zone ?? b.lieux?.[0]?.zone ?? b.ou?.[0]?.zone ?? "—"}</td>
                  <td className="num">{b.xp ?? "—"}</td>
                  <td>{done ? <span className="badge-ok">✓</span> : "—"}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
