import { ns } from "@/locales/ns"

/** Supabase auth errors (lib/authErrors) and the route guard (lib/auth). */
export default ns(
  {
    invalidCredentials: "E-mail ou mot de passe incorrect",
    emailExists: "Un compte existe déjà avec cet e-mail",
    weakPassword: "Mot de passe trop court (8 caractères minimum)",
    rateLimit: "Trop de demandes, réessaie dans quelques minutes",
    profileUnavailable: "Profil indisponible : {error}",
    accountDeleted: "Ce compte a été supprimé.",
    signOut: "Se déconnecter",
  },
  {
    invalidCredentials: "Wrong email or password",
    emailExists: "An account already exists with this email",
    weakPassword: "Password too short (8 characters minimum)",
    rateLimit: "Too many requests, try again in a few minutes",
    profileUnavailable: "Profile unavailable: {error}",
    accountDeleted: "This account has been deleted.",
    signOut: "Log out",
  },
  {
    invalidCredentials: "Correo o contraseña incorrectos",
    emailExists: "Ya existe una cuenta con este correo",
    weakPassword: "Contraseña demasiado corta (mínimo 8 caracteres)",
    rateLimit: "Demasiadas solicitudes, vuelve a intentarlo en unos minutos",
    profileUnavailable: "Perfil no disponible: {error}",
    accountDeleted: "Esta cuenta ha sido eliminada.",
    signOut: "Cerrar sesión",
  },
  {
    invalidCredentials: "E-mail o password errati",
    emailExists: "Esiste già un account con questa e-mail",
    weakPassword: "Password troppo corta (minimo 8 caratteri)",
    rateLimit: "Troppe richieste, riprova tra qualche minuto",
    profileUnavailable: "Profilo non disponibile: {error}",
    accountDeleted: "Questo account è stato eliminato.",
    signOut: "Esci",
  },
  {
    invalidCredentials: "邮箱或密码错误",
    emailExists: "该邮箱已注册账号",
    weakPassword: "密码太短（至少 8 个字符）",
    rateLimit: "请求过于频繁，请过几分钟再试",
    profileUnavailable: "无法加载个人资料：{error}",
    accountDeleted: "该账号已被删除。",
    signOut: "退出登录",
  },
)
