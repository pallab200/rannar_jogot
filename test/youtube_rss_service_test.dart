import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rannar_jogot/services/category_service.dart';
import 'package:rannar_jogot/services/youtube_rss_service.dart';

const String _sampleAtomXml = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns:yt="http://www.youtube.com/xml/schemas/2015" xmlns:media="http://search.yahoo.com/mrss/" xmlns="http://www.w3.org/2005/Atom">
 <link rel="self" href="http://www.youtube.com/feeds/videos.xml?channel_id=UC2FrqldzfmxVaOzOqSqIZYg"/>
 <id>yt:channel:2FrqldzfmxVaOzOqSqIZYg</id>
 <yt:channelId>2FrqldzfmxVaOzOqSqIZYg</yt:channelId>
 <title>Spice Bangla</title>
 <link rel="alternate" href="https://www.youtube.com/channel/UC2FrqldzfmxVaOzOqSqIZYg"/>
 <author>
  <name>Spice Bangla</name>
  <uri>https://www.youtube.com/channel/UC2FrqldzfmxVaOzOqSqIZYg</uri>
 </author>
 <published>2017-02-15T22:45:01+00:00</published>
 <entry>
  <id>yt:video:tCXqnUZFcB4</id>
  <yt:videoId>tCXqnUZFcB4</yt:videoId>
  <yt:channelId>UC2FrqldzfmxVaOzOqSqIZYg</yt:channelId>
  <title>One-Pan Chickpea &amp; Pasta | Easy &quot;Recipe&quot;</title>
  <link rel="alternate" href="https://www.youtube.com/watch?v=tCXqnUZFcB4"/>
  <author>
   <name>Spice Bangla</name>
   <uri>https://www.youtube.com/channel/UC2FrqldzfmxVaOzOqSqIZYg</uri>
  </author>
  <published>2026-09-03T12:11:26+00:00</published>
  <updated>2026-10-05T09:11:34+00:00</updated>
  <media:group>
   <media:title>One-Pan Chickpea &amp; Pasta</media:title>
   <media:thumbnail url="https://i1.ytimg.com/vi/tCXqnUZFcB4/hqdefault.jpg" width="480" height="360"/>
   <media:description>Classic Italian recipe with &lt;b&gt;garlic&lt;/b&gt; &amp; chickpeas.</media:description>
   <media:community>
    <media:statistics views="10989"/>
   </media:community>
  </media:group>
 </entry>
 <entry>
  <id>yt:video:short001</id>
  <yt:videoId>short001</yt:videoId>
  <yt:channelId>UC2FrqldzfmxVaOzOqSqIZYg</yt:channelId>
  <title>Quick Egg Fry #shorts</title>
  <link rel="alternate" href="https://www.youtube.com/watch?v=short001"/>
  <author>
   <name>Spice Bangla</name>
  </author>
  <published>2026-09-04T12:00:00+00:00</published>
  <media:group>
   <media:thumbnail url="https://i1.ytimg.com/vi/short001/hqdefault.jpg"/>
   <media:description>Fast #shorts snack</media:description>
   <media:community>
    <media:statistics views="500"/>
   </media:community>
  </media:group>
 </entry>
</feed>
''';

void main() {
  group('YoutubeRssService', () {
    test('parseFeedXml accurately extracts and decodes video attributes', () {
      final videos = YoutubeRssService.parseFeedXml(_sampleAtomXml);

      // short001 should be filtered out by filterSupportedFeedVideos
      expect(videos.length, 1);

      final video = videos.first;
      expect(video.id, 'tCXqnUZFcB4');
      expect(video.title, 'One-Pan Chickpea & Pasta | Easy "Recipe"');
      expect(video.channelTitle, 'Spice Bangla');
      expect(video.channelId, 'UC2FrqldzfmxVaOzOqSqIZYg');
      expect(video.thumbnailUrl, 'https://i1.ytimg.com/vi/tCXqnUZFcB4/hqdefault.jpg');
      expect(video.viewCount, '10989');
      expect(video.feedSource, 'rss');
      expect(video.publishedAt, '2026-09-03T12:11:26+00:00');
    });

    test('decodeXmlEntities correctly unescapes HTML entities', () {
      expect(
        YoutubeRssService.decodeXmlEntities('Fish &amp; Meat &quot;Special&quot; &#39;Curry&#39;'),
        'Fish & Meat "Special" \'Curry\'',
      );
    });

    test('fetchChannelVideos successfully loads and parses XML from MockClient', () async {
      final client = MockClient((request) async {
        if (request.url.queryParameters['channel_id'] == 'UC2FrqldzfmxVaOzOqSqIZYg') {
          return http.Response(_sampleAtomXml, 200, headers: {'content-type': 'application/xml'});
        }
        return http.Response('Not Found', 404);
      });

      final service = YoutubeRssService(client: client);
      final videos = await service.fetchChannelVideos('UC2FrqldzfmxVaOzOqSqIZYg');

      expect(videos.length, 1);
      expect(videos.first.id, 'tCXqnUZFcB4');
    });

    test('fetchChannelVideos handles error gracefully and returns empty list', () async {
      final client = MockClient((request) async {
        return http.Response('Server error', 500);
      });

      final service = YoutubeRssService(client: client);
      final videos = await service.fetchChannelVideos('error_channel');

      expect(videos, isEmpty);
    });

    test('fetchAllFeaturedChannels aggregates channels and paginates smoothly', () async {
      final client = MockClient((request) async {
        return http.Response(_sampleAtomXml, 200, headers: {'content-type': 'application/xml'});
      });

      final service = YoutubeRssService(client: client);
      final all = await service.fetchAllFeaturedChannels(
        channels: [
          {'name': 'Channel 1', 'channelId': 'id1'},
          {'name': 'Channel 2', 'channelId': 'id2'},
        ],
      );

      expect(all.length, 1); // Deduplicated by video ID

      final page = await service.getLatestVideos(pageSize: 10);
      expect((page['videos'] as List).length, 1);
      expect(page['source'], 'rss');
      expect(page['nextPageToken'], isNull);
    });

    test('searchVideos finds matches within title, description and channel', () async {
      final client = MockClient((request) async {
        return http.Response(_sampleAtomXml, 200, headers: {'content-type': 'application/xml'});
      });

      final service = YoutubeRssService(client: client);
      await service.fetchAllFeaturedChannels(
        channels: [{'name': 'Spice Bangla', 'channelId': 'UC2FrqldzfmxVaOzOqSqIZYg'}],
      );

      final result1 = await service.searchVideos(query: 'chickpea');
      expect((result1['videos'] as List).length, 1);

      final result2 = await service.searchVideos(query: 'nonexistentqueryxyz');
      expect((result2['videos'] as List).length, 0);
    });

    test('getCategoryVideos filters by category keywords and paginates', () async {
      final client = MockClient((request) async {
        return http.Response(_sampleAtomXml, 200, headers: {'content-type': 'application/xml'});
      });

      final service = YoutubeRssService(client: client);
      await service.fetchAllFeaturedChannels(
        channels: [{'name': 'Spice Bangla', 'channelId': 'UC2FrqldzfmxVaOzOqSqIZYg'}],
      );

      // In _sampleAtomXml, entry 1 has 'garlic' & 'chickpeas' -> matches 'dal' category keywords ('chickpea')
      final dalCategory = CategoryService().getCategoryById('dal')!;
      final result = await service.getCategoryVideos(dalCategory);
      expect((result['videos'] as List).length, 1);
      expect(result['source'], 'rss');
    });

    test('parseViewCountString correctly converts human view strings', () {
      expect(YoutubeRssService.parseViewCountString('19K'), '19000');
      expect(YoutubeRssService.parseViewCountString('1.5M views'), '1500000');
      expect(YoutubeRssService.parseViewCountString('420'), '420');
      expect(YoutubeRssService.parseViewCountString('12,345 views'), '12345');
      expect(YoutubeRssService.parseViewCountString(''), '0');
    });

    test('parseRelativeTime properly converts relative offsets', () {
      final hoursIso = YoutubeRssService.parseRelativeTime('5 hours ago');
      expect(hoursIso.contains('T'), isTrue);

      final daysIso = YoutubeRssService.parseRelativeTime('2 days ago');
      expect(daysIso.contains('T'), isTrue);

      final isoOriginal = '2026-09-03T12:11:26+00:00';
      expect(YoutubeRssService.parseRelativeTime(isoOriginal), isoOriginal);
    });

    test('parseVideosFromWebJson parses lockupViewModel and continuation token', () {
      final sampleWebJson = {
        'contents': {
          'twoColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'title': 'Videos',
                  'content': {
                    'richGridRenderer': {
                      'contents': [
                        {
                          'richItemRenderer': {
                            'content': {
                              'lockupViewModel': {
                                'contentId': 'sampleVid001',
                                'metadata': {
                                  'lockupMetadataViewModel': {
                                    'title': {'content': 'Traditional Bengali Ilish Macher Jhol'},
                                    'metadata': {
                                      'contentMetadataViewModel': {
                                        'metadataRows': [
                                          {
                                            'metadataParts': [
                                              {'text': {'content': '50K'}},
                                              {'text': {'content': '3 days ago'}}
                                            ]
                                          }
                                        ]
                                      }
                                    }
                                  }
                                }
                              }
                            }
                          }
                        },
                        {
                          'continuationItemRenderer': {
                            'continuationEndpoint': {
                              'continuationCommand': {
                                'token': 'token_cont_123'
                              }
                            }
                          }
                        }
                      ]
                    }
                  }
                }
              }
            ]
          }
        }
      };

      final parsed = YoutubeRssService.parseVideosFromWebJson(
        sampleWebJson,
        fallbackChannelId: 'channel_ilish',
        fallbackChannelName: 'Atanur Rannaghar',
      );

      expect(parsed.videos.length, 1);
      expect(parsed.videos.first.id, 'sampleVid001');
      expect(parsed.videos.first.title, 'Traditional Bengali Ilish Macher Jhol');
      expect(parsed.videos.first.viewCount, '50000');
      expect(parsed.videos.first.channelTitle, 'Atanur Rannaghar');
      expect(parsed.videos.first.channelId, 'channel_ilish');
      expect(parsed.continuationToken, 'token_cont_123');
    });

    test('parseVideosFromWebJson parses continuation items and videoRenderer', () {
      final sampleContinuationJson = {
        'onResponseReceivedActions': [
          {
            'appendContinuationItemsAction': {
              'continuationItems': [
                {
                  'richItemRenderer': {
                    'content': {
                      'videoRenderer': {
                        'videoId': 'vr_video_999',
                        'title': {
                          'runs': [
                            {'text': 'Special Shorshe Ilish Recipe'}
                          ]
                        },
                        'viewCountText': {'simpleText': '80K views'},
                        'publishedTimeText': {'simpleText': '1 week ago'}
                      }
                    }
                  }
                },
                {
                  'continuationItemRenderer': {
                    'continuationEndpoint': {
                      'continuationCommand': {
                        'token': 'next_token_456'
                      }
                    }
                  }
                }
              ]
            }
          }
        ]
      };

      final parsed = YoutubeRssService.parseVideosFromWebJson(
        sampleContinuationJson,
        fallbackChannelId: 'chan_vr',
        fallbackChannelName: 'Spice Bangla',
      );

      expect(parsed.videos.length, 1);
      expect(parsed.videos.first.id, 'vr_video_999');
      expect(parsed.videos.first.title, 'Special Shorshe Ilish Recipe');
      expect(parsed.videos.first.viewCount, '80000');
      expect(parsed.continuationToken, 'next_token_456');
    });
  });
}
