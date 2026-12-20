import { dict } from "../../lib/i18n";
import type { ViewProps } from "./shared";

export function SacView({ char, locale }: ViewProps) {
  const t = dict(locale);
  const hasSkill = (name: string) => char.skills.some((s) => s.name === name);
  const rules = [
    { label: t.bagKeepOre, active: hasSkill("Forge"), tag: hasSkill("Forge") ? "ACTIVE" : "AH / HV" },
    { label: t.bagKeepCloth, active: hasSkill("Couture"), tag: hasSkill("Couture") ? "ACTIVE" : "AH / HV" },
    { label: t.bagDisenchant, active: hasSkill("Enchantement"), tag: hasSkill("Enchantement") ? "ACTIVE" : "AH / HV" },
    { label: t.bagVendorSell, active: true, tag: "OK" },
  ];
  return (
    <div className="panel">
      <h2 className="detail-h">{t.bagRulesTitle}</h2>
      <p className="detail-why">{t.bagNeutralHint}</p>
      <div className="grid-cards">
        {rules.map((r, i) => (
          <div key={r.label} className="step-row card-hover" style={{ animationDelay: `${i * 55}ms`, marginBottom: 0 }}>
            <div>
              <strong>{r.label}</strong>
              <div className={r.active ? "badge-ok" : "badge-azure"} style={{ marginTop: 4 }}>{r.tag}</div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
