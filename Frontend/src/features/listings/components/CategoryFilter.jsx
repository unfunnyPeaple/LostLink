import { useCategories } from "../useCategories";

export default function CategoryFilter({ value, onChange }) {
    const { categories } = useCategories();
    
    return (
        <div className="chips" role="group" aria-label="Kategorie">
            {[{ id: "ALL", label: "Wszystkie" }, ...categories].map((c) => (
                <button
                    key={c.id}
                    className={`chip ${value === c.id ? "is-active" : ""}`}
                    aria-pressed={value === c.id}
                    onClick={() => onChange(c.id)}
                >
                    {c.label}
                </button>
            ))}
        </div>
    );
}