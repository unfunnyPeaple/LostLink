export const REPORT_REASONS = [
    { id: "SPAM", label: "Spam" },
    { id: "OFFENSIVE", label: "Treści obraźliwe" },
    { id: "FAKE", label: "Fałszywe ogłoszenie" },
    { id: "PERSONAL_DATA", label: "Dane osobowe" },
    { id: "OTHER", label: "Inne" },
];

export function reasonLabel(id) {
    return REPORT_REASONS.find((reason) => reason.id === id)?.label ?? id;
}