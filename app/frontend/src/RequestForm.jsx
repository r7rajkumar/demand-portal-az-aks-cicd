import { useState } from 'react';

const RESOURCE_TYPES = ['aks-namespace', 'acr-repo', 'storage-account', 'key-vault-secret', 'vnet-peering'];

export default function RequestForm({ onSubmit, submitting }) {
  const [requester, setRequester] = useState('');
  const [resourceType, setResourceType] = useState(RESOURCE_TYPES[0]);
  const [justification, setJustification] = useState('');
  const [error, setError] = useState(null);

  async function handleSubmit(e) {
    e.preventDefault();
    setError(null);
    if (!requester.trim() || !justification.trim()) {
      setError('Requester and justification are required.');
      return;
    }
    try {
      await onSubmit({ requester, resource_type: resourceType, justification });
      setRequester('');
      setJustification('');
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="request-form">
      <h2>New infrastructure request</h2>
      <div className="field-row">
        <label htmlFor="requester">Requester</label>
        <input
          id="requester"
          value={requester}
          onChange={(e) => setRequester(e.target.value)}
          placeholder="your.name"
        />
      </div>
      <div className="field-row">
        <label htmlFor="resourceType">Resource type</label>
        <select id="resourceType" value={resourceType} onChange={(e) => setResourceType(e.target.value)}>
          {RESOURCE_TYPES.map((t) => (
            <option key={t} value={t}>
              {t}
            </option>
          ))}
        </select>
      </div>
      <div className="field-row">
        <label htmlFor="justification">Justification</label>
        <textarea
          id="justification"
          rows={3}
          value={justification}
          onChange={(e) => setJustification(e.target.value)}
          placeholder="Why do you need this resource?"
        />
      </div>
      {error && <p className="error-text">{error}</p>}
      <button type="submit" disabled={submitting}>
        {submitting ? 'Submitting…' : 'Submit request'}
      </button>
    </form>
  );
}
