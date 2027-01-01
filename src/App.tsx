import { Navigate, Route, Routes } from "react-router-dom"

import { AuthProvider, Protected } from "@/lib/auth"
import { useLang } from "@/lib/i18n"
import AdminHome from "@/pages/admin/AdminHome"
import AdminTournament from "@/pages/admin/AdminTournament"
import JoinLeague from "@/pages/JoinLeague"
import Landing from "@/pages/Landing"
import LeaguePage from "@/pages/League"
import Leagues from "@/pages/Leagues"
import Login from "@/pages/Login"
import NewPassword from "@/pages/NewPassword"
import PlayerPage from "@/pages/Player"
import Points from "@/pages/Points"
import Profile from "@/pages/Profile"
import Ranking from "@/pages/Ranking"
import Rules from "@/pages/Rules"
import Season from "@/pages/Season"
import Sponsor from "@/pages/Sponsor"
import TournamentPage from "@/pages/Tournament"
import Tournaments from "@/pages/Tournaments"
import Welcome from "@/pages/Welcome"

export default function App() {
  // A language change remounts the pages, so every t() call (components and lib helpers) re-reads the language.
  const lang = useLang()
  return (
    <AuthProvider>
      <Routes key={lang}>
        <Route path="/" element={<Landing />} />
        <Route path="/connexion" element={<Login />} />
        <Route path="/nouveau-mot-de-passe" element={<NewPassword />} />
        <Route path="/bienvenue" element={<Protected onboarding><Welcome /></Protected>} />
        <Route path="/tournois" element={<Protected><Tournaments /></Protected>} />
        <Route path="/tournois/:id" element={<Protected><TournamentPage /></Protected>} />
        <Route path="/regles" element={<Rules />} />
        <Route path="/points" element={<Points />} />
        <Route path="/sponsoring" element={<Sponsor />} />
        <Route path="/saison" element={<Protected><Season /></Protected>} />
        <Route path="/saison/classement" element={<Protected><Ranking /></Protected>} />
        <Route path="/joueurs/:id" element={<Protected><PlayerPage /></Protected>} />
        <Route path="/ligues" element={<Protected><Leagues /></Protected>} />
        <Route path="/ligues/:id" element={<Protected><LeaguePage /></Protected>} />
        <Route path="/rejoindre/:code" element={<JoinLeague />} />
        <Route path="/profil" element={<Protected><Profile /></Protected>} />
        <Route path="/admin" element={<Protected admin><AdminHome /></Protected>} />
        <Route path="/admin/tournois/:id" element={<Protected admin><AdminTournament /></Protected>} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </AuthProvider>
  )
}
