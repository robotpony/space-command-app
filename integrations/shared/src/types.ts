/** A team member, as read from the team file (see mentions.ts › parseTeam). */
export interface TeamMember {
  handle: string;
  name: string;
  isMe: boolean;
}
