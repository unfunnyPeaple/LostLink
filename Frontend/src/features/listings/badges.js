
export function badgeFor(listing) {
    if (listing.status === "RETURNED") return { label: "Zwrócone", mod: "returned" };
    if (listing.status === "PICKUP") return { label: "W trakcie odbioru", mod: "pickup" };
    return listing.type === "LOST"
        ? { label: "Zgubione", mod: "lost" }
        : { label: "Znalezione", mod: "found" };
}