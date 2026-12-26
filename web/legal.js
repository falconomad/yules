'use strict';
// The texts she agrees to, and the two pages every store asks for. DRAFT: a specialist still has to review them.
// Change what a text means, and its version has to change too. Then Yules asks her again.
const VERSION = { health: '2026-12-26', sharing: '2026-12-26' };
const DRAFT = 'Draft from 26 December 2026. A specialist still has to review it.';

const LEGAL = {
  privacy: ['Privacy', [
    ['In short', 'What you write down about your cycle and your health belongs to you. Your partner only gets what you choose. There are no ads and no trackers, and nothing is sold.'],
    ['Who is responsible', 'The maker of Yules. A name, a postal address and an email address will stand here before Yules is published.'],
    ['What Yules stores about her', 'Your name, your email address and a protected form of your password. Your period dates, moods, body signs, flow, intimacy, pill, discharge, weight, temperature, notes, pregnancy, what you like and settings, as far as you enter them. When you agreed, and to which text.'],
    ['What Yules stores about him', 'The name he types in, the days he joined and last looked, and the address his phone needs for instant messages. With it his time zone and the time of his morning message, so that nothing rings at night, and for about two months which messages he got, so that none comes back too soon. He has no account.'],
    ['Why', 'Only to run the app: to show your diary, make estimates for you, and pass on what you share. Health data needs your clear yes, and Yules asks for it before you write anything down.'],
    ['Where', 'In a database run for us by Supabase in Frankfurt, Germany. It can’t be read from outside without your login. It is not encrypted against the people who run the server. A copy is on your own phone.'],
    ['Who else is involved', 'Supabase stores the data. Apple and Google deliver instant messages to his phone. They only say that there is something new, unless he switches the text on. If the app crashes and you have allowed it on your phone, Apple or Google tell us where in the app it happened. What you wrote down isn’t part of that.'],
    ['How long', 'Until you delete it. “Delete my account” removes your account and everything in it at once. Copies made as a backup may exist for a while longer. His key stops working when you remove him, or after 90 days without use.'],
    ['Your rights', 'You can see, correct, take with you and delete your data in the app: “Save my data” and “Delete my account” are in Settings. You can take back a yes at any time. You can also complain to a data protection authority.'],
  ]],
  terms: ['Terms', [
    ['What Yules is', 'A diary with estimates. It isn’t a medical device, and it doesn’t replace a doctor or a midwife.'],
    ['Not a contraceptive', 'Fertile days and all other dates ahead are estimates, and they can be wrong. Don’t rely on them to prevent or plan a pregnancy.'],
    ['Who can use it', 'You need to be at least 16.'],
    ['Your account', 'Keep your password to yourself. Give your secret code only to the person you want to share with.'],
    ['Be kind', 'Sharing is always your own choice. Nobody may push you to share, and you can pause or stop at any time.'],
    ['No promises', 'Yules is made with care, but it can fail or be late. Don’t rely on it alone for anything important, such as your pill.'],
  ]],
};
