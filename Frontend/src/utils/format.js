const DAY = 24 * 60 * 60 * 1000;

function startOfDay(date) {
    const copy = new Date(date);
    copy.setHours(0, 0, 0, 0);
    return copy;
}

export function formatListingDate(iso) {
    const date = new Date(iso);
    const days = Math.round((startOfDay(new Date()) - startOfDay(date)) / DAY);
    const time = date.toLocaleTimeString("pl-PL", { hour: "2-digit", minute: "2-digit" });

    if (days <= 0) return `Dziś, ${time}`;
    if (days === 1) return "Wczoraj";
    if (days < 7) return `${days} dni temu`;
    return date.toLocaleDateString("pl-PL");
}

export function initials(name) {
    return name
        .split(/\s+/)
        .map((part) => part[0])
        .join("")
        .slice(0, 2)
        .toUpperCase();
}

const MONTHS_GENITIVE = [
    "stycznia", "lutego", "marca", "kwietnia", "maja", "czerwca",
    "lipca", "sierpnia", "września", "października", "listopada", "grudnia",
];

export function timeAgo(iso) {
    const seconds = Math.round((new Date(iso) - Date.now()) / 1000);
    const abs = Math.abs(seconds);
    const rtf = new Intl.RelativeTimeFormat("pl", { numeric: "auto" });

    if (abs < 60) return "przed chwilą";
    if (abs < 60 * 60) return rtf.format(Math.round(seconds / 60), "minute");
    if (abs < 24 * 60 * 60) return rtf.format(Math.round(seconds / 3600), "hour");
    if (abs < 30 * 24 * 60 * 60) return rtf.format(Math.round(seconds / 86400), "day");
    return new Date(iso).toLocaleDateString("pl-PL");
}

export function formatDayMonth(iso) {
    const date = new Date(iso);
    const year = date.getFullYear() !== new Date().getFullYear() ? ` ${date.getFullYear()}` : "";
    return `${date.getDate()} ${MONTHS_GENITIVE[date.getMonth()]}${year}`;
}

export function formatTimeOfDay(iso) {
    const date = new Date(iso);
    const hours = date.getHours();
    if (hours === 0 && date.getMinutes() === 0) return null;

    let part = "Noc";
    if (hours >= 5 && hours < 12) part = "Rano";
    else if (hours >= 12 && hours < 18) part = "Popołudnie";
    else if (hours >= 18 && hours < 23) part = "Wieczór";

    const time = date.toLocaleTimeString("pl-PL", { hour: "2-digit", minute: "2-digit" });
    return `${part}, ok. ${time}`;
}

export function formatMonthYear(iso) {
    const date = new Date(iso);
    return `${MONTHS_GENITIVE[date.getMonth()]} ${date.getFullYear()}`;
}