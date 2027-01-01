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

/** Longitude, then latitude. */
export type Point = [number, number]
type Place = { en: string; at: Point } & Partial<Record<Lang, string>>

/** Where a tournament is, short enough for a tile of the calendar: by its style, else by its official name. Other languages when they differ. */
const PLACES: Record<string, Place> = {
  ao: { at: [145.0, -37.8], en: "Australian Open", zh: "澳网" },
  clay: { at: [2.3, 48.85], en: "Roland-Garros", zh: "法网" },
  wimbledon: { at: [-0.21, 51.43], en: "Wimbledon", zh: "温网" },
  usopen: { at: [-73.8, 40.7], en: "US Open", zh: "美网" },
  indianwells: { at: [-116.3, 33.7], en: "Indian Wells", zh: "印第安维尔斯" },
  miami: { at: [-80.2, 25.9], en: "Miami", zh: "迈阿密" },
  montecarlo: { at: [7.4, 43.7], en: "Monte-Carlo", es: "Montecarlo", zh: "蒙特卡洛" },
  madrid: { at: [-3.7, 40.4], en: "Madrid", zh: "马德里" },
  rome: { at: [12.5, 41.9], en: "Rome", es: "Roma", it: "Roma", zh: "罗马" },
  canada: { at: [-79.4, 43.7], en: "Canada", es: "Canadá", zh: "加拿大" },
  cincinnati: { at: [-84.3, 39.3], en: "Cincinnati", zh: "辛辛那提" },
  shanghai: { at: [121.5, 31.2], en: "Shanghai", es: "Shanghái", zh: "上海" },
  paris: { at: [2.23, 48.9], en: "Paris", es: "París", it: "Parigi", zh: "巴黎" },
  "Brisbane International": { at: [153.0, -27.5], en: "Brisbane", zh: "布里斯班" },
  "Hong Kong Tennis Open": { at: [114.2, 22.3], en: "Hong Kong", zh: "香港" },
  "Adelaide International": { at: [138.6, -34.9], en: "Adelaide", fr: "Adélaïde", es: "Adelaida", zh: "阿德莱德" },
  "ASB Classic": { at: [174.8, -36.9], en: "Auckland", zh: "奥克兰" },
  "Open Occitanie": { at: [3.9, 43.6], en: "Montpellier", zh: "蒙彼利埃" },
  "Dallas Open": { at: [-96.8, 32.8], en: "Dallas", zh: "达拉斯" },
  "ABN AMRO Open": { at: [4.5, 51.9], en: "Rotterdam", es: "Róterdam", zh: "鹿特丹" },
  "Argentina Open": { at: [-58.4, -34.6], en: "Buenos Aires", zh: "布宜诺斯艾利斯" },
  "Qatar Open": { at: [51.5, 25.3], en: "Doha", zh: "多哈" },
  "Rio Open": { at: [-43.2, -22.9], en: "Rio", es: "Río", zh: "里约" },
  "Delray Beach Open": { at: [-80.1, 26.5], en: "Delray Beach", zh: "德拉海滩" },
  "Abierto Mexicano Telcel": { at: [-99.9, 16.9], en: "Acapulco", zh: "阿卡普尔科" },
  "Dubai Tennis Championships": { at: [55.3, 25.2], en: "Dubai", fr: "Dubaï", es: "Dubái", zh: "迪拜" },
  "Chile Open": { at: [-70.7, -33.4], en: "Santiago", zh: "圣地亚哥" },
  "Tiriac Open": { at: [26.1, 44.4], en: "Bucharest", fr: "Bucarest", es: "Bucarest", it: "Bucarest", zh: "布加勒斯特" },
  "U.S. Men's Clay Court Championship": { at: [-95.4, 29.8], en: "Houston", zh: "休斯敦" },
  "Grand Prix Hassan II": { at: [-8.0, 31.6], en: "Marrakech", zh: "马拉喀什" },
  "Barcelona Open": { at: [2.2, 41.4], en: "Barcelona", fr: "Barcelone", it: "Barcellona", zh: "巴塞罗那" },
  "BMW Open": { at: [11.6, 48.1], en: "Munich", es: "Múnich", it: "Monaco", zh: "慕尼黑" },
  "Hamburg Open": { at: [10.0, 53.6], en: "Hamburg", fr: "Hambourg", es: "Hamburgo", it: "Amburgo", zh: "汉堡" },
  "Geneva Open": { at: [6.1, 46.2], en: "Geneva", fr: "Genève", es: "Ginebra", it: "Ginevra", zh: "日内瓦" },
  "Libema Open": { at: [5.3, 51.7], en: "Den Bosch", fr: "Bois-le-Duc", zh: "斯海尔托亨博斯" },
  "Boss Open": { at: [9.2, 48.8], en: "Stuttgart", it: "Stoccarda", zh: "斯图加特" },
  "Terra Wortmann Open": { at: [8.4, 52.1], en: "Halle", zh: "哈雷" },
  "Queen's Club Championships": { at: [-0.21, 51.49], en: "Queen's", zh: "女王杯" },
  "Mallorca Championships": { at: [2.5, 39.5], en: "Mallorca", fr: "Majorque", it: "Maiorca", zh: "马略卡" },
  "Eastbourne Open": { at: [0.3, 50.8], en: "Eastbourne", zh: "伊斯特本" },
  "Nordea Open": { at: [12.9, 56.4], en: "Båstad", zh: "巴斯塔德" },
  "Swiss Open Gstaad": { at: [7.3, 46.5], en: "Gstaad", zh: "格施塔德" },
  "Croatia Open Umag": { at: [13.5, 45.4], en: "Umag", it: "Umago", zh: "乌马格" },
  "Generali Open Kitzbühel": { at: [12.4, 47.4], en: "Kitzbühel", zh: "基茨比厄尔" },
  "Estoril Open": { at: [-9.4, 38.7], en: "Estoril", zh: "埃斯托里尔" },
  "DC Open": { at: [-77.0, 38.9], en: "Washington", zh: "华盛顿" },
  "Los Cabos Open": { at: [-109.9, 22.9], en: "Los Cabos", zh: "洛斯卡沃斯" },
  "Winston-Salem Open": { at: [-80.2, 36.1], en: "Winston-Salem", zh: "温斯顿-塞勒姆" },
  "Chengdu Open": { at: [104.1, 30.7], en: "Chengdu", zh: "成都" },
  "Hangzhou Open": { at: [120.2, 30.3], en: "Hangzhou", zh: "杭州" },
  "Japan Open": { at: [139.7, 35.7], en: "Tokyo", es: "Tokio", zh: "东京" },
  "China Open": { at: [116.4, 39.9], en: "Beijing", fr: "Pékin", es: "Pekín", it: "Pechino", zh: "北京" },
  "Almaty Open": { at: [76.9, 43.2], en: "Almaty", zh: "阿拉木图" },
  "Stockholm Open": { at: [18.1, 59.3], en: "Stockholm", es: "Estocolmo", it: "Stoccolma", zh: "斯德哥尔摩" },
  "Grand Prix Auvergne-Rhône-Alpes": { at: [4.8, 45.8], en: "Lyon", it: "Lione", zh: "里昂" },
  "Swiss Indoors Basel": { at: [7.6, 47.6], en: "Basel", fr: "Bâle", es: "Basilea", it: "Basilea", zh: "巴塞尔" },
  "Erste Bank Open": { at: [16.4, 48.2], en: "Vienna", fr: "Vienne", es: "Viena", zh: "维也纳" },
  "European Open": { at: [4.35, 50.85], en: "Brussels", fr: "Bruxelles", es: "Bruselas", it: "Bruxelles", zh: "布鲁塞尔" },
}

/** Not in the table (or a test tournament, which can borrow any style): its name, cut after a word when it is long. */
export function placeOf(name: string, style: string | null): string {
  const place = PLACES[style ?? ""] ?? PLACES[name]
  if (place) return place[getLang()] ?? place.en
  return name.length <= 18 ? name : `${/^.{1,16}(?=[\s-])/.exec(name)?.[0] ?? name.slice(0, 16)}…`
}

/** Where it is on the globe. None: not in the table. */
export const pointOf = (name: string, style: string | null): Point | undefined => (PLACES[style ?? ""] ?? PLACES[name])?.at
