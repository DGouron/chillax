import { Fragment, useMemo } from "react";
import { dict } from "../../lib/i18n";
import type { ViewProps } from "./shared";

export function QuetesView({ plan, char, locale }: ViewProps) {
  const t = dict(locale);
  const completed = useMemo(() => new Set(char.completed), [char.completed]);
  return (
    <div className="panel">
      <h2 className="detail-h">{t.chainsHeading}</h2>
      {(plan.chains ?? []).map((chain) => {
        const doneCount = chain.nodes.filter(([qid]) => completed.has(qid)).length;
        return (
          <div key={chain.title} className="card-accent card-hover">
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <strong>{chain.title}</strong>
              <span className="badge-accent">{doneCount} / {chain.nodes.length}</span>
            </div>
            <div className="chain-row">
              {chain.nodes.map(([qid, label], idx) => (
                <Fragment key={qid}>
                  <span className={`chain-node${completed.has(qid) ? " done" : ""}`}>
                    {completed.has(qid) ? "✓ " : ""}
                    {label}
                  </span>
                  {idx < chain.nodes.length - 1 && <span className="chain-arrow">→</span>}
                </Fragment>
              ))}
            </div>
          </div>
        );
      })}
    </div>
  );
}
