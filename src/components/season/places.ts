import { getLang, type Lang } from "@/lib/i18n"

/** The parts of the season, in order: the colour of a tournament (index.css, --court-…). */
export const COURTS = ["australia", "sunshine", "clay", "grass", "summer", "asia", "indoor"] as const
export type Court = (typeof COURTS)[number]

const COURT_OF_STYLE: Record<string, Court> = {
  ao: "australia", indianwells: "sunshine", miami: "sunshine", montecarlo: "clay", madrid: "clay", rome: "clay", clay: "clay",
  wimbledon: "grass", canada: "summer", cincinnati: "summer", usopen: "summer", shanghai: "asia", paris: "indoor",
}

/** From its style, else from the day it starts: the calendar has the same shape every year. */
export function courtOf(style: string | null, start?: Date): Court {
  if (style && COURT_OF_STYLE[style]) return COURT_OF_STYLE[style]
  const day = start ? (start.getMonth() + 1) * 100 + start.getDate() : 700
  if (day < 130) return "australia"
  if (day < 325) return "sunshine"
  if (day < 605) return "clay"
  if (day < 710) return "grass"
  if (day < 914) return "summer"
  return day < 1016 ? "asia" : "indoor"
}

type Place = { en: string } & Partial<Record<Lang, string>>

/** Where a tournament is, short enough for a tile of the calendar: by its style, else by its official name. Other languages when they differ. */
const PLACES: Record<string, Place> = {
  ao: { en: "Australian Open", zh: "澳网" },
  clay: { en: "Roland-Garros", zh: "法网" },
  wimbledon: { en: "Wimbledon", zh: "温网" },
  usopen: { en: "US Open", zh: "美网" },
  indianwells: { en: "Indian Wells", zh: "印第安维尔斯" },
  miami: { en: "Miami", zh: "迈阿密" },
  montecarlo: { en: "Monte-Carlo", es: "Montecarlo", zh: "蒙特卡洛" },
  madrid: { en: "Madrid", zh: "马德里" },
  rome: { en: "Rome", es: "Roma", it: "Roma", zh: "罗马" },
  canada: { en: "Canada", es: "Canadá", zh: "加拿大" },
  cincinnati: { en: "Cincinnati", zh: "辛辛那提" },
  shanghai: { en: "Shanghai", es: "Shanghái", zh: "上海" },
  paris: { en: "Paris", es: "París", it: "Parigi", zh: "巴黎" },
  "Brisbane International": { en: "Brisbane", zh: "布里斯班" },
  "Hong Kong Tennis Open": { en: "Hong Kong", zh: "香港" },
  "Adelaide International": { en: "Adelaide", fr: "Adélaïde", es: "Adelaida", zh: "阿德莱德" },
  "ASB Classic": { en: "Auckland", zh: "奥克兰" },
  "Open Occitanie": { en: "Montpellier", zh: "蒙彼利埃" },
  "Dallas Open": { en: "Dallas", zh: "达拉斯" },
  "ABN AMRO Open": { en: "Rotterdam", es: "Róterdam", zh: "鹿特丹" },
  "Argentina Open": { en: "Buenos Aires", zh: "布宜诺斯艾利斯" },
  "Qatar Open": { en: "Doha", zh: "多哈" },
  "Rio Open": { en: "Rio", es: "Río", zh: "里约" },
  "Delray Beach Open": { en: "Delray Beach", zh: "德拉海滩" },
  "Abierto Mexicano Telcel": { en: "Acapulco", zh: "阿卡普尔科" },
  "Dubai Tennis Championships": { en: "Dubai", fr: "Dubaï", es: "Dubái", zh: "迪拜" },
  "Chile Open": { en: "Santiago", zh: "圣地亚哥" },
  "Tiriac Open": { en: "Bucharest", fr: "Bucarest", es: "Bucarest", it: "Bucarest", zh: "布加勒斯特" },
  "U.S. Men's Clay Court Championship": { en: "Houston", zh: "休斯敦" },
  "Grand Prix Hassan II": { en: "Marrakech", zh: "马拉喀什" },
  "Barcelona Open": { en: "Barcelona", fr: "Barcelone", it: "Barcellona", zh: "巴塞罗那" },
  "BMW Open": { en: "Munich", es: "Múnich", it: "Monaco", zh: "慕尼黑" },
  "Hamburg Open": { en: "Hamburg", fr: "Hambourg", es: "Hamburgo", it: "Amburgo", zh: "汉堡" },
  "Geneva Open": { en: "Geneva", fr: "Genève", es: "Ginebra", it: "Ginevra", zh: "日内瓦" },
  "Libema Open": { en: "Den Bosch", fr: "Bois-le-Duc", zh: "斯海尔托亨博斯" },
  "Boss Open": { en: "Stuttgart", it: "Stoccarda", zh: "斯图加特" },
  "Terra Wortmann Open": { en: "Halle", zh: "哈雷" },
  "Queen's Club Championships": { en: "Queen's", zh: "女王杯" },
  "Mallorca Championships": { en: "Mallorca", fr: "Majorque", it: "Maiorca", zh: "马略卡" },
  "Eastbourne Open": { en: "Eastbourne", zh: "伊斯特本" },
  "Nordea Open": { en: "Båstad", zh: "巴斯塔德" },
  "Swiss Open Gstaad": { en: "Gstaad", zh: "格施塔德" },
  "Croatia Open Umag": { en: "Umag", it: "Umago", zh: "乌马格" },
  "Generali Open Kitzbühel": { en: "Kitzbühel", zh: "基茨比厄尔" },
  "Estoril Open": { en: "Estoril", zh: "埃斯托里尔" },
  "DC Open": { en: "Washington", zh: "华盛顿" },
  "Los Cabos Open": { en: "Los Cabos", zh: "洛斯卡沃斯" },
  "Winston-Salem Open": { en: "Winston-Salem", zh: "温斯顿-塞勒姆" },
  "Chengdu Open": { en: "Chengdu", zh: "成都" },
  "Hangzhou Open": { en: "Hangzhou", zh: "杭州" },
  "Japan Open": { en: "Tokyo", es: "Tokio", zh: "东京" },
  "China Open": { en: "Beijing", fr: "Pékin", es: "Pekín", it: "Pechino", zh: "北京" },
  "Almaty Open": { en: "Almaty", zh: "阿拉木图" },
  "Stockholm Open": { en: "Stockholm", es: "Estocolmo", it: "Stoccolma", zh: "斯德哥尔摩" },
  "Grand Prix Auvergne-Rhône-Alpes": { en: "Lyon", it: "Lione", zh: "里昂" },
  "Swiss Indoors Basel": { en: "Basel", fr: "Bâle", es: "Basilea", it: "Basilea", zh: "巴塞尔" },
  "Erste Bank Open": { en: "Vienna", fr: "Vienne", es: "Viena", zh: "维也纳" },
  "European Open": { en: "Brussels", fr: "Bruxelles", es: "Bruselas", it: "Bruxelles", zh: "布鲁塞尔" },
}

/** Not in the table (or a test tournament, which can borrow any style): its name, cut after a word when it is long. */
export function placeOf(name: string, style: string | null): string {
  const place = PLACES[style ?? ""] ?? PLACES[name]
  if (place) return place[getLang()] ?? place.en
  return name.length <= 18 ? name : `${/^.{1,16}(?=[\s-])/.exec(name)?.[0] ?? name.slice(0, 16)}…`
}
