// Flagged: line 2 (one), line 3 (one), line 4 (two). Line 5 is clean.
export const A = () => <input className="border px-2 focus:border-2 focus:ring-2" />;
export const B = () => <textarea className="p-2 focus-visible:p-3 focus:border-blue-500" />;
export const C = () => <div className="group-focus-within:h-24 focus:text-lg" />;
export const D = () => <input className="border focus:border-transparent focus:ring focus:outline-none focus:ring-offset-2 focus:border-l-blue-400 focus:placeholder-gray-400" />;
