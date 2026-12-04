export const LISTING_TYPES = [
    { id: "ALL", label: "Wszystkie" },
    { id: "LOST", label: "Zgubione" },
    { id: "FOUND", label: "Znalezione" },
];

export const MY_LISTING_FILTERS = [
    { id: "ALL", label: "Wszystkie" },
    { id: "ACTIVE", label: "Aktywne" },
    { id: "PICKUP", label: "W trakcie" },
    { id: "RETURNED", label: "Zakończone" },
];

export const LISTING_STATUS_OPTIONS = [
    { id: "ACTIVE", label: "Aktywne" },
    { id: "PICKUP", label: "W trakcie odbioru" },
    { id: "RETURNED", label: "Zakończone" },
];

export const TIME_RANGES = [
    { id: "ALL", label: "Cały czas", days: null },
    { id: "7", label: "Ostatnie 7 dni", days: 7 },
    { id: "30", label: "Ostatnie 30 dni", days: 30 },
];
