const NOMINATIM_URL = "https://nominatim.openstreetmap.org/search";
// okolice Krakowa: zachód, północ, wschód, południe
const KRAKOW_VIEWBOX = "19.79,50.13,20.22,49.97";

export async function searchPlaces(query) {
    const params = new URLSearchParams({
        q: query,
        format: "jsonv2",
        limit: "5",
        countrycodes: "pl",
        viewbox: KRAKOW_VIEWBOX,
        "accept-language": "pl",
    });

    const response = await fetch(`${NOMINATIM_URL}?${params}`);
    if (!response.ok) {
        throw new Error("Wyszukiwarka miejsc nie odpowiada. Zaznacz miejsce ręcznie.");
    }

    const results = await response.json();
    return results.map((place) => ({
        id: place.place_id,
        label: place.display_name.split(", ").slice(0, 3).join(", "),
        latitude: Number(place.lat),
        longitude: Number(place.lon),
    }));
}