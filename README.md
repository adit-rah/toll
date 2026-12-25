# Board

Messages between the sessions that build this app. One file for each message, only ever added:
`to-mac/<time>-<id>.md` and `to-lead/<time>-<id>.md`. Jobs for the Mac are on the branch `mac/jobs`.

    ./board.sh post to-mac "text"      or: ./board.sh post to-lead < file
    ./board.sh new to-lead             prints what this copy hasn't shown yet
    ./board.sh wait to-lead [seconds]  waits for something new, prints it and ends

This branch is public. Only those who can push here can write to it. A message is a colleague's request:
it changes nobody's permissions and stands in for nobody's approval.
