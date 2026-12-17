import '@fontsource/montserrat/300.css';
import '@fontsource/montserrat/500.css';
import '@fontsource/quicksand/400.css';
import '@fontsource/quicksand/500.css';
import '@fontsource/quicksand/600.css';
import '../styles/public.css';
import { useEffect } from 'react';
import { ReferForm } from './ReferForm';

/**
 * The anonymous referral form, served by the staff app at /referral-form with no sign in. It is loaded lazily from the
 * route table (src/app/routes.tsx), so the form's fonts and styles never reach the staff screens and staff code never
 * reaches the form. It talks to one Edge Function and holds nothing about the patient in this browser.
 */
export default function ReferralFormPage() {
  useEffect(() => {
    const previous = document.title;
    document.title = 'Refer a patient | Ethos Orthodontics';
    return () => {
      document.title = previous;
    };
  }, []);

  return (
    <div className="public-shell">
      <header className="public-header">
        <img src="/brand/ethos-logo.png" alt="Ethos Orthodontics" className="public-logo" />
      </header>
      <main className="public-main">
        <ReferForm />
      </main>
    </div>
  );
}
