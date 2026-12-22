import LegalPage, { LegalSection, LegalNotice } from './LegalPage';

export default function TeenSafety() {
  return (
    <LegalPage
      title="Teen & Guardian Safety"
      subtitle="How BuddyUp Fit keeps 16 and 17 year olds safe, and what a parent or guardian is responsible for."
      updatedAt="December 2026"
    >
      <LegalNotice>
        BuddyUp Fit is for people aged 16 and over. If you are under 16 you may not create an
        account. If you are 16 or 17, a parent or guardian has to confirm your account before you
        can use it.
      </LegalNotice>

      <LegalSection title="1. Who can join">
        <div className="space-y-2">
          <p><strong>16 and 17:</strong> you need a parent or guardian co-owner on your account.</p>
          <p><strong>18 and over:</strong> a standard account.</p>
          <p><strong>Under 16:</strong> not permitted. Accounts we discover belong to someone under 16 are deactivated.</p>
        </div>
      </LegalSection>

      <LegalSection title="2. Guardian confirmation (dual activation)">
        <div className="space-y-2">
          <p>Your account is not fully activated when you register. Both of these must happen:</p>
          <p>1. You verify your own email address.</p>
          <p>2. Your guardian accepts their invitation and confirms the account.</p>
          <p>
            Until both are done, sign-in is blocked. A guardian invitation can be declined, can
            expire, and can be replaced with a different guardian.
          </p>
        </div>
      </LegalSection>

      <LegalSection title="3. Verifying a guardian">
        <div className="space-y-2">
          <p>
            A guardian may be asked to verify their identity and their relationship to you, for
            example with a government ID and a document showing guardianship. Documents are
            reviewed by our staff, stored encrypted, and only visible to the review team.
          </p>
          <p>
            We never show your guardian's documents to you, and your guardian does not automatically
            see your private messages or content. The permissions they hold are shared-account
            settings such as whether you can spend or receive direct messages.
          </p>
        </div>
      </LegalSection>

      <LegalSection title="4. What a teen account can access">
        <div className="space-y-2">
          <p>
            Teen accounts get a separate content pipeline from adult accounts. Feeds, discovery,
            gyms, communities and the marketplace only serve results marked safe for teens. Content
            rated mature is not shown, and some product or event categories are restricted.
          </p>
          <p>
            Spending, direct messages from people you are not connected to, and joining certain
            spaces can be limited or switched off by your guardian.
          </p>
          <p>
            Recommendations, search and notifications follow the same rules: if content is not
            teen-safe, it does not reach you through a side door.
          </p>
        </div>
      </LegalSection>

      <LegalSection title="5. Rules for everyone">
        <div className="space-y-2">
          <p><strong>No grooming or sexual content involving minors.</strong> It is removed and reported to the authorities.</p>
          <p><strong>No pressuring a teen for personal information, photos, money, or off-platform contact.</strong></p>
          <p><strong>Be honest about your age.</strong> Falsifying your age is a violation and can end your account.</p>
          <p><strong>Report.</strong> Use the report action on any profile, post, message or live. Reports from or about teen accounts are prioritised.</p>
        </div>
      </LegalSection>

      <LegalSection title="6. Privacy and data">
        <div className="space-y-2">
          <p>
            We store only what we need to verify age and guardianship, and we keep documents only
            for as long as the review and legal obligations require. Guardians can ask us to
            access, correct or delete their teen's data, subject to legal requirements.
          </p>
          <p>
            Data is handled under our <a href="/privacy">Privacy Policy</a> and the
            <a href="/community-guidelines"> Community Guidelines</a>.
          </p>
        </div>
      </LegalSection>

      <LegalSection title="7. Turning 18">
        <div className="space-y-2">
          <p>
            When you turn 18 the guardian requirement ends automatically. The guardian link can be
            kept for family accountability, but it no longer gates your account.
          </p>
        </div>
      </LegalSection>
    </LegalPage>
  );
}
