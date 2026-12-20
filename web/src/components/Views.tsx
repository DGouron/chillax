import { RouteView } from "./views/RouteView";
import { MetiersView } from "./views/MetiersView";
import { SacView } from "./views/SacView";
import { DecouvertesView } from "./views/DecouvertesView";
import { LivresView } from "./views/LivresView";
import { QuetesView } from "./views/QuetesView";
import { StatsView } from "./views/StatsView";
import { PersosView } from "./views/PersosView";
import type { ViewProps } from "./views/shared";

export function Views(props: ViewProps) {
  switch (props.tab) {
    case "route":
      return <RouteView {...props} />;
    case "metiers":
      return <MetiersView {...props} />;
    case "sac":
      return <SacView {...props} />;
    case "decouvertes":
      return <DecouvertesView {...props} />;
    case "livres":
      return <LivresView {...props} />;
    case "quetes":
      return <QuetesView {...props} />;
    case "stats":
      return <StatsView {...props} />;
    case "persos":
      return <PersosView {...props} />;
  }
}
