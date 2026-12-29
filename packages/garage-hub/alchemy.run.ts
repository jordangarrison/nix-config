import { postgresState } from "@alchemy.run/sql/PostgresState";
import * as Alchemy from "alchemy";
import { Config, Effect } from "effect";
import * as Nix from "alchemy-nix";

export default Alchemy.Stack(
  "GarageHub",
  {
    providers: Nix.providers(),
    state: postgresState({ url: Config.Redacted("STATE_DATABASE_URL") }),
  },
  Effect.gen(function* () {
    const hub = yield* Nix.Service("Production", {
      host: "endeavour",
      name: "hub-prod",
      port: 3020,
      healthPath: "/api/hub/health",
      package: "../nix-config#garage-hub",
    });
    return { release: hub.storePath };
  }),
);
