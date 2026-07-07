import { render, screen } from '@testing-library/react';
import '@testing-library/jest-dom';
import StatusPill from '../StatusPill.jsx';

test('renders pending status', () => {
  render(<StatusPill status="pending" />);
  expect(screen.getByText('pending')).toBeInTheDocument();
});

test('renders approved status', () => {
  render(<StatusPill status="approved" />);
  expect(screen.getByText('approved')).toBeInTheDocument();
});
