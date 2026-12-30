import { track } from "@/lib/analytics"
import { dbError } from "@/lib/i18n"
import { supabase, type Tournament } from "@/lib/supabase"

/** Signs me up for a tournament. Resolves to what went wrong, in the current language, or null. */
export async function joinTournament({ id, name, category }: Pick<Tournament, "id" | "name" | "category">): Promise<string | null> {
  const { error } = await supabase.rpc("join_tournament", { p_tournament_id: id })
  if (error) return dbError(error.message)
  track("tournament_joined", { tournament_id: id, tournament_name: name, category })
  return null
}
